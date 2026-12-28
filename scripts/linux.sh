#!/bin/bash
source scripts/sources.sh
apt-get update -qq
apt-get install -y --no-install-recommends git ca-certificates wget curl gcc-aarch64-linux-gnu \
    g++-aarch64-linux-gnu libc6-dev-arm64-cross cmake meson ninja-build mmdebstrap \
    arch-test qemu-user qemu-user-binfmt build-essential pkg-config python3 xz-utils file patch bc \
    bison flex libssl-dev device-tree-compiler rsync gdisk fdisk kmod e2fsprogs \
    u-boot-tools sudo locales zstd uuid-runtime
git config --global --add safe.directory /src
arch-test arm64
if [[ $1 == multimedia ]]; then
    setup_port
    # FFmpeg compiles small host utilities in addition to the ARM64 binaries.
    cc --version
    aarch64-linux-gnu-gcc --version
    sed -i 's| >/dev/null)$|)|' "$WORK/port/scripts/build-multimedia.sh"
    bash "$WORK/port/scripts/build-multimedia.sh" || {
        find "$WORK/port/.cache/multimedia/build" -name config.log -exec tail -n 55 {} \;
        exit 1
    }
    cp "$UP"/multimedia/*.deb "$OUT/"
    cd "$OUT"
    sha256sum ./*.deb > MEDIA.SHA256
    exit
fi

source scripts/port.sh
bash "$WORK/port/scripts/fetch-npu.sh"
(cd /src/media && sha256sum -c MEDIA.SHA256)
mkdir -p "$UP/multimedia"
cp /src/media/*.deb "$UP/multimedia/"
ab="$WORK/armbian"
checkout armbian/build "$ARMBIAN" "$ab"
mkdir -p "$ab/userpatches"
cp -a "$UP/." "$ab/userpatches/"
(
    cd "$ab"
    ./compile.sh build BOARD=kray-som-rkc BRANCH=vendor RELEASE=trixie \
        BUILD_DESKTOP=no BUILD_MINIMAL=no KERNEL_CONFIGURE=no EXPERT=yes \
        KRAY_PROPRIETARY=no KRAY_DEMO=no KRAY_OPEN_TFA=no \
        PREFER_DOCKER=no COMPRESS_OUTPUTIMAGE=img HOSTNAME=zeron \
        KERNEL_BTF=no
)
images=("$ab"/output/images/*.img)
[[ ${#images[@]} == 1 && -s ${images[0]} ]]
source scripts/finish.sh
