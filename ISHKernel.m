//
//  ISHKernel.m
//  极简AI 本地Linux
//
//  改写自 OpenMinis ISHKernel.m 与 iSH 上游 AppDelegate.m 的 boot 序列
//  （均为 GPLv3，见 ISHKernel.h 头注释）。只保留最小 boot：
//  内存上限、mount_root、become_first_process、设备节点、proc/devpts、
//  DNS bind mount、exit_hook、console TTY、create_stdio。
//  不 exec init shell——命令由 ISHShellExecutor 以 init 子进程方式逐条跑。
//

#import "ISHKernel.h"

#include <arpa/inet.h>
#include <errno.h>
#include <limits.h>
#include <netdb.h>
#include <pthread.h>
#include <resolv.h>
#include <signal.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#import <mach/mach.h>
#import <os/proc.h>

#include "ish/debug.h"
#include "ish/misc.h"
#include "ish/kernel/calls.h"
#include "ish/kernel/fs.h"
#include "ish/kernel/init.h"
#include "ish/kernel/mm.h"
#include "ish/kernel/task.h"
#include "ish/fs/dev.h"
#include "ish/fs/devices.h"
#include "ish/fs/fake.h"
#include "ish/fs/fd.h"
#include "ish/fs/path.h"
#include "ish/fs/sock.h"
#include "ish/fs/tty.h"

NSNotificationName const ISHProcessExitedNotification = @"ISHProcessExitedNotification";

#pragma mark - die 处理

// iSH 内部 die() 默认 abort 整个 App；换成只挂起当前 guest 线程，
// 免得 guest 出事把聊天一起带走（OpenMinis 同款做法）。
static void sk_die_handler(const char *msg) {
    NSLog(@"ISHKernel: die() called: %s", msg);
    sigset_t all;
    sigfillset(&all);
    pthread_sigmask(SIG_BLOCK, &all, NULL);
    select(0, NULL, NULL, NULL, NULL); // 永远睡下去，这条 guest 线程不要了
    __builtin_unreachable();
}

#pragma mark - 内存上限

// guest 匿名内存上限按这台手机实际可用内存算（os_proc_available_memory），
// 给 guest 八成、App 留两成；除以宿主 page size（16KB）而不是 guest 的 4KB，
// 否则实际授权的是四倍（OpenMinis 实测踩过）。
static void sk_install_anon_cap(void) {
    size_t avail = os_proc_available_memory();
    size_t hostPage = (size_t)getpagesize();
    if (avail == 0 || hostPage == 0) {
        NSLog(@"ISHKernel: os_proc_available_memory 不可用，用默认内存上限");
        return;
    }
    long pages = (long)((double)avail * 0.8 / (double)hostPage);
    ish_set_anon_page_limit(pages);
    NSLog(@"ISHKernel: guest 内存上限约 %.0f MB（可用 %.0f MB）",
          (double)pages * (double)hostPage / (1024 * 1024),
          (double)avail / (1024 * 1024));
}

// 周期把真实 jetsam 余量喂给内核内存 governor（250ms 一次）。
static void sk_memory_governor_tick(bool pressureCritical) {
    task_vm_info_data_t info;
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    uint64_t footprint = 0;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) == KERN_SUCCESS)
        footprint = info.phys_footprint;
    uint64_t avail = (uint64_t)os_proc_available_memory();
    if (footprint == 0 || avail == 0)
        return;
    ish_set_memory_status(footprint + avail, avail, pressureCritical);
}

static void sk_memory_governor_start(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        dispatch_queue_t q = dispatch_get_global_queue(QOS_CLASS_UTILITY, 0);
        static dispatch_source_t timer;
        timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, q);
        dispatch_source_set_timer(timer, DISPATCH_TIME_NOW,
                                  250 * NSEC_PER_MSEC, 50 * NSEC_PER_MSEC);
        dispatch_source_set_event_handler(timer, ^{ sk_memory_governor_tick(false); });
        dispatch_resume(timer);
        static dispatch_source_t pressure;
        pressure = dispatch_source_create(DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0,
                                          DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL,
                                          q);
        dispatch_source_set_event_handler(pressure, ^{
            bool critical = (dispatch_source_get_data(pressure) & DISPATCH_MEMORYPRESSURE_CRITICAL) != 0;
            sk_memory_governor_tick(critical);
        });
        dispatch_resume(pressure);
    });
    sk_memory_governor_tick(false);
}

#pragma mark - Console TTY

// init 的 stdio 接在 console 上；我们不跑交互 shell，输出只打日志。
static int sk_tty_write(struct tty *tty, const void *buf, size_t len, bool blocking) {
    (void)tty; (void)blocking;
    if (len > 0) {
        NSString *text = [[NSString alloc] initWithBytes:buf length:len
                                                encoding:NSUTF8StringEncoding];
        if (text.length > 0)
            NSLog(@"ISHKernel console: %@", text);
    }
    return (int)len;
}

static int sk_tty_init(struct tty *tty) { (void)tty; return 0; }
static void sk_tty_cleanup(struct tty *tty) { (void)tty; }

static struct tty_driver_ops sk_console_ops = {
    .init = sk_tty_init,
    .write = sk_tty_write,
    .cleanup = sk_tty_cleanup,
};
DEFINE_TTY_DRIVER(sk_console_driver, &sk_console_ops, TTY_CONSOLE_MAJOR, 8);

#pragma mark - 进程退出

// exit_hook 在 pids_lock 持有时被调用，只能存 pid/code 然后异步发通知。
// 只报 init 和 init 的直接子进程（ISHShellExecutor 的命令都是 init 子进程）。
static void sk_handle_exit(struct task *task, int code) {
    if (task->parent != NULL && task->parent->parent != NULL)
        return;
    pid_t pid = task->pid;
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter]
            postNotificationName:ISHProcessExitedNotification
                          object:nil
                        userInfo:@{@"pid": @(pid), @"code": @(code)}];
    });
}

#pragma mark - ISHKernel

@implementation ISHKernel {
    BOOL _isBooted;
    NSString *_rootPath;
    NSString *_dnsHostPath;
}

+ (ISHKernel *)shared {
    static ISHKernel *instance = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ instance = [[ISHKernel alloc] init]; });
    return instance;
}

- (BOOL)isBooted { return _isBooted; }

- (int)bootWithRootPath:(NSString *)rootPath {
    if (_isBooted)
        return 0;

    sk_install_anon_cap();
    sk_memory_governor_start();
    die_handler = sk_die_handler;

    // AF_NETLINK stub：Go 等程序探路由表要用，host 环境变量控制，guest 里 export 没用
    setenv("ISH_NETLINK_STUB", "1", 0);

    _rootPath = rootPath;
    NSString *dataPath = [rootPath stringByAppendingPathComponent:@"data"];
    int err = mount_root(&fakefs, dataPath.fileSystemRepresentation);
    if (err < 0) {
        NSLog(@"ISHKernel: mount_root 失败 %d", err);
        return err;
    }
    char canonical[PATH_MAX];
    if (realpath(dataPath.fileSystemRepresentation, canonical) != NULL)
        fakefs_set_rootfs_data_path(canonical);

    err = become_first_process();
    if (err < 0) {
        NSLog(@"ISHKernel: become_first_process 失败 %d", err);
        return err;
    }
    current->thread = pthread_self();

    [self createDeviceNodes];

    do_mount(&procfs, "proc", "/proc", "", 0);
    do_mount(&devptsfs, "devpts", "/dev/pts", "", 0);
    generic_mkdirat(AT_PWD, "/dev/shm", 01777);
    generic_mkdirat(AT_PWD, "/workspace", 0755);
    generic_setattrat(AT_PWD, "/", (struct attr){.type = attr_mode, .mode = 0755}, false);

    [self mountDnsConfig];
    [self setUpUnixSocketPrefix];

    exit_hook = sk_handle_exit;

    tty_drivers[TTY_CONSOLE_MAJOR] = &sk_console_driver;
    set_console_device(TTY_CONSOLE_MAJOR, 1);
    err = create_stdio("/dev/console", TTY_CONSOLE_MAJOR, 1);
    if (err < 0)
        NSLog(@"ISHKernel: create_stdio 失败 %d（非致命）", err);

    _isBooted = YES;
    NSLog(@"ISHKernel: boot 完成，rootfs=%@", rootPath);
    return 0;
}

- (void)createDeviceNodes {
    generic_mkdirat(AT_PWD, "/dev", 0755);
    generic_mkdirat(AT_PWD, "/dev/pts", 0755);
    generic_mknodat(AT_PWD, "/dev/tty1", S_IFCHR | 0666, dev_make(TTY_CONSOLE_MAJOR, 1));
    generic_mknodat(AT_PWD, "/dev/tty2", S_IFCHR | 0666, dev_make(TTY_CONSOLE_MAJOR, 2));
    generic_mknodat(AT_PWD, "/dev/console", S_IFCHR | 0666, dev_make(TTY_ALTERNATE_MAJOR, DEV_CONSOLE_MINOR));
    generic_mknodat(AT_PWD, "/dev/tty", S_IFCHR | 0666, dev_make(TTY_ALTERNATE_MAJOR, DEV_TTY_MINOR));
    generic_mknodat(AT_PWD, "/dev/ptmx", S_IFCHR | 0666, dev_make(TTY_ALTERNATE_MAJOR, DEV_PTMX_MINOR));
    generic_mknodat(AT_PWD, "/dev/null", S_IFCHR | 0666, dev_make(MEM_MAJOR, DEV_NULL_MINOR));
    generic_mknodat(AT_PWD, "/dev/zero", S_IFCHR | 0666, dev_make(MEM_MAJOR, DEV_ZERO_MINOR));
    generic_mknodat(AT_PWD, "/dev/full", S_IFCHR | 0666, dev_make(MEM_MAJOR, DEV_FULL_MINOR));
    generic_mknodat(AT_PWD, "/dev/random", S_IFCHR | 0666, dev_make(MEM_MAJOR, DEV_RANDOM_MINOR));
    generic_mknodat(AT_PWD, "/dev/urandom", S_IFCHR | 0666, dev_make(MEM_MAJOR, DEV_URANDOM_MINOR));
}

- (int)bindMountPath:(NSString *)linuxPath toHostPath:(NSString *)hostPath {
    if (!_isBooted)
        return -1;
    int err = fakefs_bind_mount(linuxPath.UTF8String,
                                hostPath.fileSystemRepresentation, false);
    if (err < 0)
        NSLog(@"ISHKernel: bind mount %@ -> %@ 失败 %d", linuxPath, hostPath, err);
    return err;
}

#pragma mark DNS

// /etc/resolv.conf bind mount 到 Library/SKChat/dns/resolv.conf，
// 之后改 host 文件 guest 立刻可见；内容填手机当前 DNS，兜底 8.8.8.8。
- (void)mountDnsConfig {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *library = [NSSearchPathForDirectoriesInDomains(
        NSLibraryDirectory, NSUserDomainMask, YES) firstObject];
    NSString *dnsDir = [library stringByAppendingPathComponent:@"SKChat/dns"];
    _dnsHostPath = [dnsDir stringByAppendingPathComponent:@"resolv.conf"];
    [fm createDirectoryAtPath:dnsDir withIntermediateDirectories:YES
                   attributes:nil error:nil];
    if (![fm fileExistsAtPath:_dnsHostPath]) {
        [@"nameserver 8.8.8.8\nnameserver 8.8.4.4\n"
            writeToFile:_dnsHostPath atomically:YES
               encoding:NSUTF8StringEncoding error:nil];
    }
    int err = fakefs_bind_mount("/etc/resolv.conf",
                                _dnsHostPath.fileSystemRepresentation, false);
    if (err < 0) {
        NSLog(@"ISHKernel: resolv.conf bind mount 失败 %d，用 VFS 直写兜底", err);
        [self writeResolvConfViaVFS];
        return;
    }
    [self refreshDns];
}

- (NSString *)currentResolvConf {
    NSMutableString *conf = [NSMutableString string];
    struct __res_state res;
    if (res_ninit(&res) == 0) {
        if (res.dnsrch[0] != NULL) {
            [conf appendString:@"search"];
            for (int i = 0; res.dnsrch[i] != NULL; i++)
                [conf appendFormat:@" %s", res.dnsrch[i]];
            [conf appendString:@"\n"];
        }
        union res_sockaddr_union servers[NI_MAXSERV];
        int found = res_getservers(&res, servers, NI_MAXSERV);
        char address[NI_MAXHOST];
        for (int i = 0; i < found; i++) {
            union res_sockaddr_union s = servers[i];
            if (s.sin.sin_len == 0)
                continue;
            if (getnameinfo((struct sockaddr *)&s.sin, s.sin.sin_len,
                            address, sizeof(address), NULL, 0, NI_NUMERICHOST) == 0)
                [conf appendFormat:@"nameserver %s\n", address];
        }
        res_ndestroy(&res);
    }
    if (![conf containsString:@"nameserver"])
        [conf appendString:@"nameserver 8.8.8.8\nnameserver 8.8.4.4\n"];
    return conf;
}

- (void)refreshDns {
    if (!_dnsHostPath)
        return;
    [[self currentResolvConf] writeToFile:_dnsHostPath atomically:YES
                                 encoding:NSUTF8StringEncoding error:nil];
}

- (void)writeResolvConfViaVFS {
    struct task *prev = current;
    current = pid_get_task(1);
    if (current) {
        NSString *conf = [self currentResolvConf];
        struct fd *fd = generic_open("/etc/resolv.conf",
                                     O_WRONLY_ | O_CREAT_ | O_TRUNC_, 0666);
        if (!IS_ERR(fd)) {
            fd->ops->write(fd, conf.UTF8String,
                           [conf lengthOfBytesUsingEncoding:NSUTF8StringEncoding]);
            fd_close(fd);
        }
    }
    current = prev;
}

#pragma mark Unix socket 前缀

// guest AF_UNIX socket 的 host 路径前缀要指到 App 沙盒 tmp，且总长不能超
// sun_path 104 字节（sock.c 里 sprintf 不查长度）。/private 前缀去掉省 8 字节。
- (void)setUpUnixSocketPrefix {
#if TARGET_OS_SIMULATOR
    NSLog(@"ISHKernel: 模拟器不改 unix socket 前缀");
#else
    NSString *tempDir = NSTemporaryDirectory();
    if ([tempDir hasPrefix:@"/private/"])
        tempDir = [tempDir substringFromIndex:strlen("/private")];
    NSString *prefix = [tempDir stringByAppendingString:@"ishsock"];
    const size_t kSunPathMax = sizeof(((struct sockaddr_un *)0)->sun_path);
    if (strlen(prefix.UTF8String) + 12 >= kSunPathMax) {
        NSLog(@"ISHKernel: unix socket 前缀太长，保持默认，guest AF_UNIX 可能失败");
        return;
    }
    sock_tmp_prefix = strdup(prefix.UTF8String);
#endif
}

@end
