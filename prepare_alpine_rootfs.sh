#!/bin/bash
set -e

# ============================================================================
# Alpine aarch64 rootfs 准备脚本（极简AI 用）
# 改写自 OpenMinis 的 deps/prepare_alpine_rootfs.sh（GPLv3，
# https://github.com/OpenMinis/OpenMinis）：下载 Alpine minirootfs，
# 用 iSH 的 fakefsify 转成 fakefs 格式（data/ + meta.db），打成 zip 进 App 包，
# 首次使用时在手机上解压到 Documents。
#
# 前置：curl、meson、ninja、libarchive（fakefsify 依赖）
# 用法：./prepare_alpine_rootfs.sh   （仓库根目录执行，iSH 源码在 deps/ish）
# 产物：deps/resources/alpine-rootfs.zip（内含 alpine-rootfs/data + meta.db）
# ============================================================================

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ISH_DIR="$ROOT_DIR/deps/ish"
OUTPUT_DIR="$ROOT_DIR/deps/resources"
CACHE_DIR="$ROOT_DIR/deps/.cache"

ALPINE_VERSION="3.21"
ALPINE_MINOR="0"
ALPINE_ARCH="aarch64"
ALPINE_MIRROR="https://dl-cdn.alpinelinux.org/alpine"

log() { echo "[rootfs] $1"; }
fail() { echo "[rootfs] 错误: $1" >&2; exit 1; }

command -v curl >/dev/null || fail "需要 curl"
command -v meson >/dev/null || fail "需要 meson"
command -v ninja >/dev/null || fail "需要 ninja"
[ -d "$ISH_DIR" ] || fail "找不到 iSH 源码目录 $ISH_DIR"

# ---- 下载 Alpine minirootfs ----
mkdir -p "$CACHE_DIR"
ROOTFS_FILE="alpine-minirootfs-${ALPINE_VERSION}.${ALPINE_MINOR}-${ALPINE_ARCH}.tar.gz"
ROOTFS_PATH="$CACHE_DIR/$ROOTFS_FILE"
ROOTFS_URL="${ALPINE_MIRROR}/v${ALPINE_VERSION}/releases/${ALPINE_ARCH}/${ROOTFS_FILE}"
if [ ! -f "$ROOTFS_PATH" ]; then
    log "下载 $ROOTFS_URL"
    curl -fL -o "$ROOTFS_PATH" "$ROOTFS_URL"
fi
log "rootfs 包: $(du -h "$ROOTFS_PATH" | cut -f1)"

# ---- 编 fakefsify（宿主机工具，依赖 libarchive）----
BUILD_DIR="$ISH_DIR/build-native"
if [ ! -x "$BUILD_DIR/tools/fakefsify" ]; then
    log "编译 fakefsify…"
    # libarchive 是 keg-only，meson 找不到时靠 PKG_CONFIG_PATH 指路
    if command -v brew >/dev/null; then
        LA_PREFIX="$(brew --prefix libarchive 2>/dev/null || true)"
        if [ -n "$LA_PREFIX" ]; then
            export PKG_CONFIG_PATH="$LA_PREFIX/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
            log "libarchive: $LA_PREFIX"
        fi
    fi
    if [ ! -f "$BUILD_DIR/build.ninja" ]; then
        (cd "$ISH_DIR" && meson setup "$BUILD_DIR" \
            --buildtype=release \
            -Dlog="" \
            -Dkernel=ish \
            -Dengine=asbestos \
            -Dguest_arch=arm64)
    fi
    ninja -C "$BUILD_DIR" tools/fakefsify
fi
[ -x "$BUILD_DIR/tools/fakefsify" ] || fail "fakefsify 没编出来"

# ---- 转 fakefs ----
OUTPUT_ROOTFS="$OUTPUT_DIR/alpine-rootfs"
rm -rf "$OUTPUT_ROOTFS"
mkdir -p "$OUTPUT_DIR"
log "fakefsify 转换…"
"$BUILD_DIR/tools/fakefsify" "$ROOTFS_PATH" "$OUTPUT_ROOTFS"
[ -d "$OUTPUT_ROOTFS/data" ] && [ -f "$OUTPUT_ROOTFS/meta.db" ] || fail "fakefs 转换失败（缺 data/ 或 meta.db）"

# ---- 极简配置（直接写 data/ 里的文件；注意：只改已有文件内容或加目录，
#      新文件在 meta.db 里没记录 guest 看不见，所以配置都写进已有文件）----
DATA="$OUTPUT_ROOTFS/data"
mkdir -p "$DATA/dev" "$DATA/proc" "$DATA/sys" "$DATA/tmp" "$DATA/run" \
         "$DATA/root" "$DATA/home" "$DATA/workspace"

if [ -f "$DATA/etc/passwd" ]; then
    sed -i.bak 's|^root:.*|root:x:0:0:root:/root:/bin/sh|' "$DATA/etc/passwd"
    rm -f "$DATA/etc/passwd.bak"
fi

cat >> "$DATA/etc/profile" << 'EOF'

# 极简AI 本地Linux
export PS1='\u@jijian:\w\$ '
export TERM=xterm-256color
export HOME=/root
export LANG=C.UTF-8
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
alias ll='ls -la'
alias la='ls -A'
EOF

# resolv.conf 启动后会被 bind mount 覆盖成手机当前 DNS，这里先给兜底
cat > "$DATA/etc/resolv.conf" << 'EOF'
nameserver 8.8.8.8
nameserver 8.8.4.4
EOF

cat > "$DATA/etc/apk/repositories" << EOF
https://dl-cdn.alpinelinux.org/alpine/v${ALPINE_VERSION}/main
https://dl-cdn.alpinelinux.org/alpine/v${ALPINE_VERSION}/community
EOF

# ---- 打 zip（层级必须是 alpine-rootfs/data + alpine-rootfs/meta.db）----
rm -f "$OUTPUT_DIR/alpine-rootfs.zip"
(cd "$OUTPUT_DIR" && zip -qr "alpine-rootfs.zip" "alpine-rootfs" -x "*.db-shm" -x "*.db-wal")
[ -f "$OUTPUT_DIR/alpine-rootfs.zip" ] || fail "zip 没打出来"
log "完成: alpine-rootfs.zip $(du -h "$OUTPUT_DIR/alpine-rootfs.zip" | cut -f1)"
unzip -l "$OUTPUT_DIR/alpine-rootfs.zip" | head -15
unzip -l "$OUTPUT_DIR/alpine-rootfs.zip" | grep -q "alpine-rootfs/meta.db" \
    || fail "zip 层级不对：找不到 alpine-rootfs/meta.db"
unzip -l "$OUTPUT_DIR/alpine-rootfs.zip" | grep -q "alpine-rootfs/data/bin/sh" \
    || fail "zip 层级不对：找不到 alpine-rootfs/data/bin/sh"
log "zip 层级校验通过"
