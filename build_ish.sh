#!/bin/bash
set -e

# ============================================================================
# iSH-ARM64 静态库构建脚本（极简AI 用，iOS 真机 arm64）
# 改写自 OpenMinis 的 deps/build_ish.sh（GPLv3，https://github.com/OpenMinis/OpenMinis），
# 保留其交叉编译方式，删掉模拟器/AOT/JIT 部分：只编真机三库 + VDSO，
# guest 用 Asbestos 解释器（不生成机器码，自签可跑）。
#
# 前置：Xcode iOS SDK、meson（pip3 install meson）、ninja、llvm（编 VDSO）、libarchive
# 用法：./build_ish.sh   （在仓库根目录执行，iSH 源码在 deps/ish）
# 产物：deps/libs/*.a、deps/include/ish/**、deps/resources/libvdso.so.elf
# ============================================================================

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ISH_DIR="$ROOT_DIR/deps/ish"
OUTPUT_LIBS="$ROOT_DIR/deps/libs"
OUTPUT_INCLUDE="$ROOT_DIR/deps/include"
OUTPUT_RESOURCES="$ROOT_DIR/deps/resources"
IOS_DEPLOYMENT_TARGET="14.0"

log() { echo "[build_ish] $1"; }
fail() { echo "[build_ish] 错误: $1" >&2; exit 1; }

[ -d "$ISH_DIR" ] || fail "找不到 iSH 源码目录 $ISH_DIR（build.yml 应先 clone）"
command -v meson >/dev/null || fail "需要 meson（pip3 install meson）"
command -v ninja >/dev/null || fail "需要 ninja（brew install ninja）"
xcode-select -p >/dev/null 2>&1 || fail "需要 Xcode 命令行工具"

# iSH 自带子模块（如 deps/libapps）
if [ ! -e "$ISH_DIR/deps/libapps/.git" ]; then
    log "初始化 iSH 子模块…"
    (cd "$ISH_DIR" && git submodule update --init --recursive)
fi

BUILD_DIR="$ISH_DIR/build-ios"
mkdir -p "$BUILD_DIR"
IOS_SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
log "iOS SDK: $IOS_SDK"

cat > "$BUILD_DIR/ios-cross.txt" << EOF
[binaries]
c = ['clang', '-arch', 'arm64', '-isysroot', '$IOS_SDK', '-miphoneos-version-min=$IOS_DEPLOYMENT_TARGET']
ar = 'ar'
strip = 'strip'
pkg-config = 'false'

[host_machine]
system = 'darwin'
cpu_family = 'aarch64'
cpu = 'aarch64'
endian = 'little'

[built-in options]
c_args = []
c_link_args = ['-L$IOS_SDK/usr/lib']

[properties]
needs_exe_wrapper = true
sys_root = '$IOS_SDK'
library_dirs = ['$IOS_SDK/usr/lib']
EOF

cd "$ISH_DIR"
# b_ndebug=true：release 关掉内核 assert，避免 assert 失败在用户手机上 abort 整个 App
# （OpenMinis 踩过这个坑，见其 build_ish.sh 注释）
# 不开 jit：纯 Asbestos 解释器，不需要可执行内存和 AOT 镜像
meson setup "$BUILD_DIR" \
    --cross-file "$BUILD_DIR/ios-cross.txt" \
    --buildtype=release \
    -Db_ndebug=true \
    -Dlog="" \
    -Dlog_handler=nslog \
    -Dkernel=ish \
    -Dengine=asbestos \
    -Dguest_arch=arm64 \
    --wipe 2>/dev/null || \
meson setup "$BUILD_DIR" \
    --cross-file "$BUILD_DIR/ios-cross.txt" \
    --buildtype=release \
    -Db_ndebug=true \
    -Dlog="" \
    -Dlog_handler=nslog \
    -Dkernel=ish \
    -Dengine=asbestos \
    -Dguest_arch=arm64

log "ninja 编三库…"
ninja -C "$BUILD_DIR" libish.a libish_emu.a libfakefs.a

log "ninja 编 VDSO…"
ninja -C "$BUILD_DIR" vdso/arm64/libvdso.so.elf

cd "$ROOT_DIR"
mkdir -p "$OUTPUT_LIBS" "$OUTPUT_RESOURCES"
cp "$BUILD_DIR/libish.a" "$BUILD_DIR/libish_emu.a" "$BUILD_DIR/libfakefs.a" "$OUTPUT_LIBS/"
cp "$BUILD_DIR/vdso/arm64/libvdso.so.elf" "$OUTPUT_RESOURCES/"
[ -s "$OUTPUT_RESOURCES/libvdso.so.elf" ] || fail "VDSO 是空的（多半 llvm 没装好），guest 会起不来，停"

# 头文件：桥接层 include 的是 ish/kernel/... 这种路径
log "拷贝头文件…"
mkdir -p "$OUTPUT_INCLUDE/ish"/{emu,kernel,fs/proc,util,platform,asbestos}
cp "$ISH_DIR/debug.h" "$ISH_DIR/misc.h" "$OUTPUT_INCLUDE/ish/"
[ -f "$ISH_DIR/xX_main_Xx.h" ] && cp "$ISH_DIR/xX_main_Xx.h" "$OUTPUT_INCLUDE/ish/" || true
cp "$ISH_DIR"/emu/*.h "$OUTPUT_INCLUDE/ish/emu/"
cp "$ISH_DIR"/kernel/*.h "$OUTPUT_INCLUDE/ish/kernel/"
cp "$ISH_DIR"/fs/*.h "$OUTPUT_INCLUDE/ish/fs/"
cp "$ISH_DIR"/fs/proc/*.h "$OUTPUT_INCLUDE/ish/fs/proc/" 2>/dev/null || true
cp "$ISH_DIR"/util/*.h "$OUTPUT_INCLUDE/ish/util/" 2>/dev/null || true
cp "$ISH_DIR"/platform/*.h "$OUTPUT_INCLUDE/ish/platform/"
cp "$ISH_DIR"/asbestos/*.h "$OUTPUT_INCLUDE/ish/asbestos/"
mkdir -p "$OUTPUT_INCLUDE/ish/asbestos/guest-arm64/gadgets-aarch64"
cp "$ISH_DIR"/asbestos/guest-arm64/gadgets-aarch64/*.h \
    "$OUTPUT_INCLUDE/ish/asbestos/guest-arm64/gadgets-aarch64/" 2>/dev/null || true
cp "$ISH_DIR"/asbestos/gadgets-generic.h "$OUTPUT_INCLUDE/ish/asbestos/" 2>/dev/null || true
mkdir -p "$OUTPUT_INCLUDE/ish/emu/arch/arm64" "$OUTPUT_INCLUDE/ish/kernel/arch/arm64"
cp "$ISH_DIR"/emu/arch/arm64/*.h "$OUTPUT_INCLUDE/ish/emu/arch/arm64/" 2>/dev/null || true
cp "$ISH_DIR"/kernel/arch/arm64/*.h "$OUTPUT_INCLUDE/ish/kernel/arch/arm64/" 2>/dev/null || true
[ -f "$BUILD_DIR/cpu-offsets.h" ] && cp "$BUILD_DIR/cpu-offsets.h" "$OUTPUT_INCLUDE/ish/" || true
if [ -f "$ISH_DIR/deps/config.h" ]; then
    mkdir -p "$OUTPUT_INCLUDE/ish/deps"
    cp "$ISH_DIR/deps/config.h" "$OUTPUT_INCLUDE/ish/deps/"
fi
# RootfsPatch.bundle（启动时应用的 rootfs overlay）若有就带上
if [ -d "$ISH_DIR/app/RootfsPatch.bundle" ]; then
    cp -r "$ISH_DIR/app/RootfsPatch.bundle" "$OUTPUT_RESOURCES/"
fi

log "完成："
ls -lh "$OUTPUT_LIBS"/*.a "$OUTPUT_RESOURCES"/libvdso.so.elf
file "$OUTPUT_LIBS/libish.a" || true
