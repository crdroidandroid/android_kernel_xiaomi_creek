#!/bin/bash
# build-kernel.sh TOP OBJ: build the kernel and every module from kernel/xiaomi/creek and stage them for the ROM.
# Called by Android.mk; OBJ/stage gets kernel, vendor_ramdisk/, vendor_dlkm/ and system_dlkm/ as named in the modules.list files.
# Host tools needed: make bc bison flex perl python3 rsync pahole modprobe, headers of libssl and libelf.
set -euo pipefail
TOP=$(cd "$1" && pwd); mkdir -p "$2"; OBJ=$(cd "$2" && pwd); HERE=$TOP/device/xiaomi/creek-kernel
K=$TOP/kernel/xiaomi/creek; export TC=$TOP/prebuilts/clang/kernel/neutron-06092026/bin
J=${KERNEL_JOBS:-$(nproc)}; LOG=$OBJ/logs; ST=$OBJ/stage; mkdir -p "$LOG"
die() { echo "creek-kernel: $*" >&2; exit 1; }
[ -x "$TC/clang" ] || die "no compiler in $TC (run '. build/envsetup.sh' with network access)"
[ -f "$K/scripts/build.sh" ] || die "no kernel source in $K"
[ -d "$K/src/wlan-src/qcacld-3.0" ] || die "no Wi-Fi source in $K/src/wlan-src"
for t in make bc bison flex perl python3 rsync pahole modprobe; do command -v $t >/dev/null || die "host tool missing: $t"; done
rm -rf "$ST"

# External modules build inside their source folder, so they get a copy. The kernel itself builds in OBJ/out.
mkdir -p "$OBJ/src"
rsync -a --delete --exclude=/kernel --exclude=.git "$K/src/" "$OBJ/src/"
ln -sfn "$K/src/kernel" "$OBJ/src/kernel"

echo "creek-kernel: kernel (log: $LOG/kernel.log)"
"$K/scripts/build.sh" "$K/src/kernel" "$OBJ/out" "$J" > "$LOG/kernel.log" 2>&1 || { tail -n 40 "$LOG/kernel.log" >&2; die "kernel build failed"; }
echo "creek-kernel: modules (log: $LOG/modules.log)"
SRC=$OBJ/src KSRC=$OBJ/src/kernel J=$J "$K/scripts/build-modules.sh" -o "$OBJ/out" > "$LOG/modules.log" 2>&1 || { cat "$LOG/modules.log" >&2; die "module build failed"; }

mkdir -p "$ST.tmp"; rm -rf "$ST.tmp"
python3 -I "$HERE/stage.py" "$OBJ/out" "$OBJ/src" "$HERE" "$ST.tmp"
find "$ST.tmp" -name '*.ko' -print0 | xargs -0 -n 40 "$TC/llvm-strip" --strip-debug
# the system_dlkm modules are protected GKI modules: sign them with this build's key, after stripping
for m in $(find "$ST.tmp/system_dlkm" -name '*.ko'); do "$OBJ/out/scripts/sign-file" sha1 "$OBJ/out/certs/signing_key.pem" "$OBJ/out/certs/signing_key.x509" "$m"; done
cp "$OBJ/out/arch/arm64/boot/Image" "$ST.tmp/kernel"
# every import of every module must exist with the right checksum
PYTHONDONTWRITEBYTECODE=1 python3 "$K/scripts/check-imports.py" "$OBJ/out/Module.symvers" "$ST.tmp" > "$LOG/imports.log" 2>&1 || { tail -n 20 "$LOG/imports.log" >&2; die "module imports broken"; }
tail -n 1 "$LOG/imports.log"
mv "$ST.tmp" "$ST"
echo "creek-kernel: done, $(find "$ST" -name '*.ko' | wc -l) modules"
