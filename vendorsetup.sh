# Fetch the kernel compiler once: Neutron Clang 24, release 06092026, pinned by checksum.
# Runs from build/envsetup.sh because the build itself has no network access.
_creek_neutron() {
    local top="${ANDROID_BUILD_TOP:-$PWD}" rel=06092026
    local sum=531083928c8e37f6b31e324dbfd0b5a8323f989b1c57ff2c1368b889b5b1bd30
    local dir="$top/prebuilts/clang/kernel/neutron-$rel" tmp
    [ -f "$dir/.ok" ] && return 0
    [ -d "$top/device/xiaomi/creek-kernel" ] || return 0
    echo "creek-kernel: fetching Neutron Clang $rel"
    mkdir -p "$top/prebuilts/clang/kernel" || return 1
    tmp=$(mktemp -d "$top/prebuilts/clang/kernel/.neutron.XXXXXX") || return 1
    if curl -fL --retry 3 -o "$tmp/n.tar.zst" "https://github.com/Neutron-Toolchains/clang-build-catalogue/releases/download/$rel/neutron-clang-$rel.tar.zst" &&
       echo "$sum  $tmp/n.tar.zst" | sha256sum -c --quiet && mkdir "$tmp/tc" && tar -I zstd -xf "$tmp/n.tar.zst" -C "$tmp/tc"; then
        rm -rf "$dir"; mv "$tmp/tc" "$dir" && touch "$dir/.ok"
    else
        echo "creek-kernel: could not fetch Neutron Clang; the kernel will not build" >&2
    fi
    rm -rf "$tmp"
}
_creek_neutron
unset -f _creek_neutron
