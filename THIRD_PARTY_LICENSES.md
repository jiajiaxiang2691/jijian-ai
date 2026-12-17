# 第三方开源组件

极简AI 以 GPLv3 开源（见 LICENSE），源码：https://github.com/jiajiaxiang2691/jijian-ai

## iSH-ARM64（本地Linux 内核模拟器）

- 协议：GPL-3.0（另有 LICENSE.IOS 附加条款）
- 源码：https://github.com/OpenMinis/ish-arm64
- 本 App 链接的版本：commit `8a61cd5d3a6e226d6a56cfd556123b8658225f69`
  （与 OpenMinis 子模块 deps/ish 锁定的 commit 一致，构建时由 build.yml clone 并 checkout）
- 桥接层（ISHKernel / ISHShellExecutor）与构建脚本（build_ish.sh /
  prepare_alpine_rootfs.sh）改写自 OpenMinis（GPLv3，
  https://github.com/OpenMinis/OpenMinis）与 iSH 上游 app 代码，文件头保留出处说明。

## Alpine Linux（本地Linux 系统）

- 版本：Alpine Linux 3.21.0 aarch64 minirootfs
- 来源：https://dl-cdn.alpinelinux.org/alpine/v3.21/releases/aarch64/
- 聚合许可：musl libc（MIT）、BusyBox（GPL-2.0）、apk-tools（GPL-2.0）等，
  各包许可见 Alpine 官方说明 https://alpinelinux.org/about/

## Citadel（SSH）

- 协议：MIT
- 源码：https://github.com/orlandos-nl/Citadel （0.11.1）
- 其依赖 SwiftNIO 等为 Apache-2.0。

## ZIPFoundation（rootfs 解压）

- 协议：MIT
- 源码：https://github.com/weichsel/ZIPFoundation

## PRoot（安卓版本地Linux）

- 协议：GPL-2.0
- 源码：https://github.com/termux/proot
- 安卓版与 iOS 版同仓库同版本发布，整体按 GPLv3 分发。
