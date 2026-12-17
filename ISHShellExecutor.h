//
//  ISHShellExecutor.h
//  极简AI 本地Linux
//
//  进程级命令执行：每条命令起一个 /bin/sh -c 子进程（init 的子进程），
//  stdout/stderr 走管道逐块回调，退出码由 exit_hook 通知回收。
//  思路改写自 iSH 上游 app/ISHShellExecutor（GPLv3，
//  https://github.com/OpenMinis/ish-arm64），接口按极简AI 需要收窄。
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface ISHShellResult : NSObject
@property (nonatomic, readonly) int exitCode;      ///< guest 退出码，-1 表示没跑起来/超时
@property (nonatomic, readonly) int pid;           ///< guest pid
@property (nonatomic, readonly) BOOL timedOut;
@property (nonatomic, readonly, copy) NSString *output;       ///< stdout 全文
@property (nonatomic, readonly, copy) NSString *errorOutput;  ///< stderr 全文
@end

/// 输出块回调（主队列），isStdErr 区分 stderr
typedef void (^ISHShellOutputCallback)(NSString *chunk, BOOL isStdErr);
typedef void (^ISHShellCompletionCallback)(ISHShellResult *result);

@interface ISHShellExecutor : NSObject

/// 异步跑一条 shell 命令（/bin/sh -c）。kernel 必须已 boot。
/// @return guest pid，负数表示没跑起来（completion 也会收到失败结果）
+ (int)executeCommand:(NSString *)command
      outputCallback:(nullable ISHShellOutputCallback)outputCallback
          completion:(nullable ISHShellCompletionCallback)completion;

/// 同步跑一条命令并等它结束；timeout 秒超时后 SIGKILL 并返回 timedOut 结果。
/// 不要在主线程调用。
+ (ISHShellResult *)executeCommandSync:(NSString *)command
                               timeout:(NSTimeInterval)timeout
                        outputCallback:(nullable ISHShellOutputCallback)outputCallback;

/// 杀一个 guest 进程（signal 用 guest 信号号，如 9=SIGKILL、15=SIGTERM）
+ (BOOL)killProcess:(int)pid signal:(int)signal;

@end

NS_ASSUME_NONNULL_END
