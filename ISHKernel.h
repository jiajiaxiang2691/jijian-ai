//
//  ISHKernel.h
//  极简AI 本地Linux
//
//  iSH-ARM64 内核的最小 ObjC 封装：boot、设备节点、DNS、bind mount。
//  改写自 OpenMinis 的 ISHKernel（GPLv3，https://github.com/OpenMinis/OpenMinis）
//  与 iSH 上游 app/AppDelegate.m 的 boot 序列（GPLv3，
//  https://github.com/OpenMinis/ish-arm64），删掉了 native offload、JIT/AOT、
//  诊断等我们不用的部分。命令执行不在这里，见 ISHShellExecutor。
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// guest 进程退出通知（只报 init 和 init 的直接子进程）。
/// userInfo: @"pid" @(pid), @"code" @(退出码)
extern NSNotificationName const ISHProcessExitedNotification;

@interface ISHKernel : NSObject

@property (class, readonly) ISHKernel *shared;
@property (nonatomic, readonly) BOOL isBooted;

/// 启动内核并挂载 rootfs。rootPath 是 fakefs 根目录（里面有 data/ 和 meta.db）。
/// 内核只能 boot 一次；已 boot 时直接返回 0。
/// @return 0 成功，负数是 iSH 错误码
- (int)bootWithRootPath:(NSString *)rootPath;

/// 把手机上的一个目录 bind mount 到 guest 路径（如 /workspace）。
/// guest 路径的父目录必须已存在；boot 后调用。
/// @return 0 成功，负数失败
- (int)bindMountPath:(NSString *)linuxPath toHostPath:(NSString *)hostPath;

/// 重新读手机当前 DNS，更新 guest 的 /etc/resolv.conf（网络切换后调用）。
- (void)refreshDns;

@end

NS_ASSUME_NONNULL_END
