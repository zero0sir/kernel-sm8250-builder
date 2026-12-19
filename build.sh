#!/bin/bash
# bitra DroidSpaces kernel build (runs in GitHub Actions)
set -euxo pipefail
sudo apt-get install -y -qq device-tree-compiler libelf-dev cpio kmod zstd lz4 || true
curl -L -o /tmp/proton.zip https://github.com/kdrag0n/proton-clang/archive/refs/tags/20210522.zip
unzip -q /tmp/proton.zip -d /tmp
export PATH=/tmp/proton-clang-20210522/bin:$PATH
mv /tmp/proton-clang-20210522/bin/ld /tmp/proton-clang-20210522/bin/ld.proton-bak; clang --version
git clone --depth=1 -b Entropy-1.7 https://github.com/bijoyv9/android_kernel_realme_sm8250 bitra-kernel
curl -L -o droidspaces.config https://raw.githubusercontent.com/zero0sir/gtneo2-droidspaces-kernel/main/droidspaces.config
cd bitra-kernel
git rev-parse HEAD | tee ../kernel-commit.txt
mkdir -p /tmp/patches
curl -L -o /tmp/patches/01.patch "https://raw.githubusercontent.com/ravindu644/Droidspaces-OSS/main/Documentation/resources/kernel-patches/non-GKI/01.fix_kernel_panic_in_xt_qtaguid.patch"
curl -L -o /tmp/patches/02.patch "https://raw.githubusercontent.com/ravindu644/Droidspaces-OSS/main/Documentation/resources/kernel-patches/non-GKI/02.fix_restore%20cgroup%20file%20prefix%20handling%20.patch"
for p in /tmp/patches/01.patch /tmp/patches/02.patch; do
  echo "== $p"; head -5 "$p"
  patch -p1 --forward < "$p" || echo "PATCH_FAILED $p"
done
export ARCH=arm64 SUBARCH=arm64
make O=out ARCH=arm64 CC=clang HOSTCC=gcc HOSTCXX=g++ vendor/kona-perf_defconfig
./scripts/kconfig/merge_config.sh -O out -m out/.config arch/arm64/configs/vendor/oplus.config ../droidspaces.config
make O=out ARCH=arm64 CC=clang HOSTCC=gcc HOSTCXX=g++ olddefconfig
echo "=== KEY CONFIG ==="
grep -E "CONFIG_(PID_NS|IPC_NS|SYSVIPC|POSIX_MQUEUE|DEVTMPFS|USER_NS|CGROUP_PIDS|BRIDGE_NETFILTER|CGROUP_DEVICE|ANDROID_PARANOID_NETWORK|LOCALVERSION=|ARCH_KONA|OPLUS_SM8250_CHARGER)" out/.config || true
cp out/.config ../final.config
make O=out ARCH=arm64 CC=clang HOSTCC=gcc HOSTCXX=g++ LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- CLANG_TRIPLE=aarch64-linux-gnu- -j"$(nproc)" Image.gz dtbs 2>&1 | tee ../build.log
ls -lh out/arch/arm64/boot/
cd ..
mkdir -p pkg
cp -v bitra-kernel/out/arch/arm64/boot/Image.gz pkg/
cp -v bitra-kernel/out/arch/arm64/boot/Image pkg/ || true
cp -v final.config kernel-commit.txt build.log pkg/
find bitra-kernel/out/arch/arm64/boot/dts -name "*.dtb" -exec cp -v {} pkg/ \; || true
(cd pkg && sha256sum * > SHA256SUMS.txt && cat SHA256SUMS.txt)
zip -r9 bitra-droidspaces-kernel.zip pkg
ls -lh *.zip
echo BUILD_OK
