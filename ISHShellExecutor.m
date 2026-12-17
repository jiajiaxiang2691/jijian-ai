//
//  ISHShellExecutor.m
//  极简AI 本地Linux
//
//  改写自 iSH 上游 app/ISHShellExecutor.m（GPLv3，见 .h 头注释）。
//  与上游的差别：管道用阻塞读 + 独立线程（上游是非阻塞轮询），
//  completion 只触发一次（含超时/失败路径），超时会收尾 bookkeeping，
//  避免 reader 线程和 context 泄漏（OpenMinis 在这上面栽过）。
//

#import "ISHShellExecutor.h"
#import "ISHKernel.h"

#include <errno.h>
#include <fcntl.h>
#include <string.h>
#include <unistd.h>

#include "ish/kernel/calls.h"
#include "ish/kernel/fs.h"
#include "ish/kernel/init.h"
#include "ish/kernel/signal.h"
#include "ish/kernel/task.h"
#include "ish/fs/fd.h"
#include "ish/fs/real.h"

#pragma mark - Result

@interface ISHShellResult ()
@property (nonatomic, readwrite) int exitCode;
@property (nonatomic, readwrite) int pid;
@property (nonatomic, readwrite) BOOL timedOut;
@property (nonatomic, readwrite, copy) NSString *output;
@property (nonatomic, readwrite, copy) NSString *errorOutput;
@end

@implementation ISHShellResult
@end

#pragma mark - Context

@interface ISHShellContext : NSObject {
    int _outPipe[2];
    int _errPipe[2];
}
@property (nonatomic) int guestPid;
@property (nonatomic, copy) ISHShellOutputCallback outputCallback;
@property (nonatomic, copy) ISHShellCompletionCallback completion;
@property (nonatomic) NSMutableString *stdoutBuffer;
@property (nonatomic) NSMutableString *stderrBuffer;
@property (nonatomic) dispatch_semaphore_t waitSemaphore;
@property (atomic) BOOL finished;
- (int *)outPipe;
- (int *)errPipe;
- (void)closeWriteEnds;
- (void)closeAll;
@end

@implementation ISHShellContext

- (int *)outPipe { return _outPipe; }
- (int *)errPipe { return _errPipe; }

- (instancetype)init {
    if (self = [super init]) {
        _stdoutBuffer = [NSMutableString string];
        _stderrBuffer = [NSMutableString string];
        _outPipe[0] = _outPipe[1] = _errPipe[0] = _errPipe[1] = -1;
    }
    return self;
}

- (void)closeWriteEnds {
    if (_outPipe[1] >= 0) close(_outPipe[1]);
    if (_errPipe[1] >= 0) close(_errPipe[1]);
    _outPipe[1] = _errPipe[1] = -1;
}

- (void)closeAll {
    [self closeWriteEnds];
    if (_outPipe[0] >= 0) close(_outPipe[0]);
    if (_errPipe[0] >= 0) close(_errPipe[0]);
    _outPipe[0] = _errPipe[0] = -1;
}

@end

#pragma mark - Executor

@implementation ISHShellExecutor

static NSMutableDictionary<NSNumber *, ISHShellContext *> *_active;
static dispatch_queue_t _readerQueue;

+ (void)initialize {
    if (self == ISHShellExecutor.class) {
        _active = [NSMutableDictionary dictionary];
        _readerQueue = dispatch_queue_create("com.jiajiaxiang.skchat.linux.reader",
                                             DISPATCH_QUEUE_CONCURRENT);
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(processDidExit:)
                                                     name:ISHProcessExitedNotification
                                                   object:nil];
    }
}

+ (int)executeCommand:(NSString *)command
      outputCallback:(ISHShellOutputCallback)outputCallback
          completion:(ISHShellCompletionCallback)completion {
    ISHShellContext *ctx = [[ISHShellContext alloc] init];
    ctx.outputCallback = outputCallback;
    ctx.completion = completion;

    if (!ISHKernel.shared.isBooted) {
        [self finishContext:ctx exitCode:-1 timedOut:NO];
        return -1;
    }
    if (pipe(ctx.outPipe) < 0 || pipe(ctx.errPipe) < 0) {
        NSLog(@"ISHShellExecutor: pipe 失败 %s", strerror(errno));
        [ctx closeAll];
        [self finishContext:ctx exitCode:-1 timedOut:NO];
        return -1;
    }

    struct task *saved = current;
    int err = become_new_init_child();
    if (err < 0) {
        current = saved;
        NSLog(@"ISHShellExecutor: become_new_init_child 失败 %d", err);
        [ctx closeAll];
        [self finishContext:ctx exitCode:-1 timedOut:NO];
        return -1;
    }
    struct task *task = current;

    struct fd *stdinFd = adhoc_fd_create(&realfs_fdops);
    if (stdinFd) {
        stdinFd->real_fd = open("/dev/null", O_RDONLY);
        task->files->files[0] = stdinFd;
    }
    struct fd *stdoutFd = adhoc_fd_create(&realfs_fdops);
    if (stdoutFd) {
        stdoutFd->real_fd = dup(ctx.outPipe[1]);
        task->files->files[1] = stdoutFd;
    }
    struct fd *stderrFd = adhoc_fd_create(&realfs_fdops);
    if (stderrFd) {
        stderrFd->real_fd = dup(ctx.errPipe[1]);
        task->files->files[2] = stderrFd;
    }
    [ctx closeWriteEnds];

    // argv / envp 都是 \0 分隔、双 \0 结尾
    NSMutableData *argvData = [NSMutableData data];
    for (NSString *arg in @[@"/bin/sh", @"-c", command]) {
        [argvData appendData:[arg dataUsingEncoding:NSUTF8StringEncoding]];
        [argvData appendBytes:"" length:1];
    }
    [argvData appendBytes:"" length:1];

    static const char *envp =
        "TERM=xterm-256color\0"
        "HOME=/root\0"
        "LANG=C.UTF-8\0"
        "PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin\0"
        "PYTHONMALLOC=malloc\0";

    err = do_execve("/bin/sh", 3, argvData.bytes, envp);
    if (err < 0) {
        current = saved;
        NSLog(@"ISHShellExecutor: do_execve 失败 %d", err);
        [ctx closeAll];
        [self finishContext:ctx exitCode:-1 timedOut:NO];
        return -1;
    }

    ctx.guestPid = task->pid;
    @synchronized (_active) {
        _active[@(ctx.guestPid)] = ctx;
    }
    task_start(task);
    current = saved;

    [self startReader:ctx.outPipe[0] context:ctx isStdErr:NO];
    [self startReader:ctx.errPipe[0] context:ctx isStdErr:YES];
    return ctx.guestPid;
}

+ (ISHShellResult *)executeCommandSync:(NSString *)command
                               timeout:(NSTimeInterval)timeout
                        outputCallback:(ISHShellOutputCallback)outputCallback {
    __block ISHShellResult *result = nil;
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    __block ISHShellContext *syncCtx = nil;

    int pid = [self executeCommand:command
                    outputCallback:outputCallback
                        completion:^(ISHShellResult *r) {
        result = r;
        dispatch_semaphore_signal(sem);
    }];
    if (pid < 0) {
        // executeCommand 失败路径已同步调 completion
        if (!result) {
            result = [[ISHShellResult alloc] init];
            result.exitCode = -1;
            result.output = @"";
            result.errorOutput = @"";
        }
        return result;
    }
    @synchronized (_active) {
        syncCtx = _active[@(pid)];
    }
    syncCtx.waitSemaphore = sem;

    dispatch_time_t wait = timeout > 0
        ? dispatch_time(DISPATCH_TIME_NOW, (int64_t)(timeout * NSEC_PER_SEC))
        : DISPATCH_TIME_FOREVER;
    if (dispatch_semaphore_wait(sem, wait) != 0) {
        // 超时：杀进程并自己收尾，不等 exit 通知（可能永远不来）
        [self killProcess:pid signal:SIGKILL_];
        ISHShellContext *ctx = nil;
        @synchronized (_active) {
            ctx = _active[@(pid)];
            if (ctx) [_active removeObjectForKey:@(pid)];
        }
        if (ctx && !ctx.finished) {
            ctx.finished = YES;
            ISHShellResult *r = [[ISHShellResult alloc] init];
            r.exitCode = -1;
            r.pid = pid;
            r.timedOut = YES;
            @synchronized (ctx.stdoutBuffer) { r.output = [ctx.stdoutBuffer copy]; }
            @synchronized (ctx.stderrBuffer) { r.errorOutput = [ctx.stderrBuffer copy]; }
            result = r;
            // completion 不再调（sync 调用方已拿到结果）；reader 线程靠
            // 管道 EOF 自己退出，fd 在进程死后由 guest 关闭写端
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC),
                           dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
                [ctx closeAll];
            });
        } else if (!result) {
            // 刚好在超时瞬间正常结束了
            dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC));
        }
    }
    if (!result) {
        result = [[ISHShellResult alloc] init];
        result.exitCode = -1;
        result.pid = pid;
        result.output = @"";
        result.errorOutput = @"";
    }
    return result;
}

+ (BOOL)killProcess:(int)pid signal:(int)signal {
    struct siginfo_ info = SIGINFO_NIL;
    lock(&pids_lock);
    struct task *task = pid_get_task((dword_t)pid);
    if (task)
        send_signal(task, signal, info);
    unlock(&pids_lock);
    return task != NULL;
}

#pragma mark 退出回收

+ (void)processDidExit:(NSNotification *)note {
    int pid = [note.userInfo[@"pid"] intValue];
    int code = [note.userInfo[@"code"] intValue];
    ISHShellContext *ctx = nil;
    @synchronized (_active) {
        ctx = _active[@(pid)];
        if (ctx) [_active removeObjectForKey:@(pid)];
    }
    if (!ctx)
        return;
    // 给 reader 一点时间把管道里剩的输出读完
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC),
                   dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        [self finishContext:ctx exitCode:code timedOut:NO];
    });
}

+ (void)finishContext:(ISHShellContext *)ctx exitCode:(int)code timedOut:(BOOL)timedOut {
    if (ctx.finished)
        return;
    ctx.finished = YES;
    ISHShellResult *r = [[ISHShellResult alloc] init];
    r.exitCode = code;
    r.pid = ctx.guestPid;
    r.timedOut = timedOut;
    @synchronized (ctx.stdoutBuffer) { r.output = [ctx.stdoutBuffer copy]; }
    @synchronized (ctx.stderrBuffer) { r.errorOutput = [ctx.stderrBuffer copy]; }
    [ctx closeAll];
    if (ctx.completion) {
        ISHShellCompletionCallback cb = ctx.completion;
        dispatch_async(dispatch_get_main_queue(), ^{ cb(r); });
    }
    if (ctx.waitSemaphore)
        dispatch_semaphore_signal(ctx.waitSemaphore);
}

#pragma mark 管道读取

+ (void)startReader:(int)fd context:(ISHShellContext *)ctx isStdErr:(BOOL)isStdErr {
    if (fd < 0)
        return;
    dispatch_async(_readerQueue, ^{
        char buf[8192];
        NSMutableData *pending = [NSMutableData data];
        for (;;) {
            ssize_t n = read(fd, buf, sizeof(buf));
            if (n > 0) {
                [pending appendBytes:buf length:(NSUInteger)n];
                NSString *chunk = [self decodePending:pending final:NO];
                if (chunk.length > 0)
                    [self deliverChunk:chunk context:ctx isStdErr:isStdErr];
            } else if (n == 0) {
                break; // EOF
            } else if (errno == EINTR) {
                continue;
            } else {
                break;
            }
        }
        NSString *rest = [self decodePending:pending final:YES];
        if (rest.length > 0)
            [self deliverChunk:rest context:ctx isStdErr:isStdErr];
    });
}

+ (void)deliverChunk:(NSString *)chunk context:(ISHShellContext *)ctx isStdErr:(BOOL)isStdErr {
    NSMutableString *buffer = isStdErr ? ctx.stderrBuffer : ctx.stdoutBuffer;
    @synchronized (buffer) {
        [buffer appendString:chunk];
        // 防输出爆炸把内存吃光：只留最后 512KB
        if (buffer.length > 512 * 1024)
            [buffer deleteCharactersInRange:NSMakeRange(0, buffer.length - 512 * 1024)];
    }
    if (ctx.outputCallback) {
        ISHShellOutputCallback cb = ctx.outputCallback;
        dispatch_async(dispatch_get_main_queue(), ^{ cb(chunk, isStdErr); });
    }
}

/// UTF-8 解码，末尾不完整的多字节序列留到下一块（final 时全刷出）。
+ (NSString *)decodePending:(NSMutableData *)pending final:(BOOL)final {
    if (pending.length == 0)
        return @"";
    NSUInteger len = pending.length;
    if (!final) {
        // 从尾部找不完整的 UTF-8 序列头，最多回退 3 字节
        const unsigned char *bytes = pending.bytes;
        NSUInteger back = 0;
        while (back < 3 && back < len) {
            unsigned char c = bytes[len - 1 - back];
            if ((c & 0x80) == 0)
                break; // ASCII 结尾，完整
            if ((c & 0xC0) == 0xC0) {
                int need = (c & 0xE0) == 0xC0 ? 2 : (c & 0xF0) == 0xE0 ? 3 : 4;
                if ((int)back + 1 < need)
                    len -= back + 1; // 序列没收全，留着
                break;
            }
            back++;
        }
        if (len == 0)
            return @"";
    }
    NSData *chunk = [pending subdataWithRange:NSMakeRange(0, len)];
    [pending replaceBytesInRange:NSMakeRange(0, len) withBytes:NULL length:0];
    NSString *text = [[NSString alloc] initWithData:chunk encoding:NSUTF8StringEncoding];
    if (!text)
        text = [[NSString alloc] initWithData:chunk encoding:NSISOLatin1StringEncoding];
    return text ?: @"";
}

@end
