#!/bin/bash
source boards/my-board/common.sh
case "${1:-}" in
    uboot|kernel|dtb|rootfs) target=$1 ;;
    *) echo "用法：bash boards/my-board/build.sh uboot|kernel|dtb|rootfs" >&2; exit 2 ;;
esac
DEST="$OUT/$target"
mkdir "$DEST"
export ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-
# shellcheck source=/dev/null
source "$BOARD_DIR/$target.sh"
inputs=$(fingerprint "$target")
(
    cd "$DEST"
    printf 'component=%s\nproject=%s\ninputs=%s\n' "$target" "$GITHUB_SHA" "$inputs" > build.txt
    sha256sum -- * > SHA256SUMS
)
verify_component "$target"
