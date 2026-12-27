#!/usr/bin/env bash
# Pinned M3 kernel build driver for the iPhone 11 (N104 / A13).
#
# Default (build): build Linux 7.4.0 for apple-16k with the upstream N104
#   defconfig and DTB in the pinned clang-19 toolchain container, package the
#   M3A initramfs, and write out/kernel/ with SHA256SUMS. Fails closed when
#   the container toolchain is not available.
# --check: run the static checks and report pinned inputs, boot tools, and
#   host tools. No network and no build.
# --boot:  device day only. Verify out/kernel/ against SHA256SUMS and pins,
#   fetch/check the pinned Orchard CLI, Orchard data, and m1n1 Mach-O, then
#   run the M3A Linux handoff on the attached N104 over the ibss route.
#   Needs no container engine and never runs an unverified payload.
#
# Pins live in manifests/upstreams.json and docs/07-decisions.md (D-005, D-006).
# The Orchard CLI, Orchard data, and m1n1 pins are shared with loader.sh in
# boot-pins.sh.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# Shared Orchard CLI, Orchard data, and m1n1 pins (D-005, D-006).
source "$ROOT/build-drivers/boot-pins.sh"

# --- pins -------------------------------------------------------------------
LINUX_URL="https://github.com/OrchardLinux/linux.git"
LINUX_COMMIT="a5ff1e55eb9992ecd2e7b09dd98b43437b711de9"
LINUX_VERSION="7.4.0"
ARCH="arm64"
PLATFORM="apple-16k"
DEFCONFIG="orchard_apple16k_defconfig"
DEFCONFIG_SHA256="70b478d2b647df867b1fe96fa7234362c7c1dcc4b0662db514477f74512d06ef"
KERNEL_LOCALVERSION="-orchard-$PLATFORM"
DTB_NAME="t8030-n104"
DTB_REL="arch/arm64/boot/dts/apple/$DTB_NAME.dtb"
DTB_TOKEN="apple,n104"

TOOL_COMPONENTS_URL="https://github.com/OrchardLinux/orchard/releases/download/$ORCHARD_BUILD_TAG/tool-components.tar.gz"
TOOL_COMPONENTS_SHA256="30e051ef4c0dd5a95b8e78338dbec493afefd7b66e70401fd2a7cffa1c2c0fbd"
BUSYBOX_SHA256="61781806ad3650b0b9d2b3fc6971e2bffdca967af1a95375abd0578bafff14fb"
BUSYBOX_BYTES=1846504
TOOLCHAIN_TAG="a13-kernel-toolchain:b4ed403"

BOARD="n104"

OUT="$ROOT/out/kernel"
WORK="$ROOT/out/kernel-work"
SRC="$WORK/linux-src"
BUILD="$WORK/build"
ORCHARD_DATA="$WORK/orchard-data"
TOOLCHAIN_CTX="$WORK/toolchain"
TOOLS="$WORK/tools"
BUSYBOX="$TOOLS/busybox"
ORCHARD_BIN="$TOOLS/orchard"
M1N1_MACHO="$TOOLS/$M1N1_ASSET"
CACHE="$WORK/cache"
INITRAMFS_ROOT="$WORK/initramfs-root"
STAGE="$WORK/payload"

ENGINE=""
TOOLCHAIN_CC=""
TOOLCHAIN_IMAGE_ID=""
ASSET=""
ASSET_SHA=""
BOOTARGS=""

usage() {
    cat <<'EOF'
Usage: build-drivers/kernel.sh [--build | --check | --boot]

  --build     Build the M3 kernel outputs in out/kernel/ (default):
              Image, t8030-n104.dtb, config.gz, initramfs.cpio.gz,
              bootargs.txt, SHA256SUMS, build-info.txt.
              Needs Podman or Docker for the pinned clang-19 toolchain
              container, plus network for the pinned fetches (Linux source,
              Orchard data, tool-components.tar.gz).
              Does not touch any device or any storage on the phone.
  --check     Run the static checks and report pinned inputs, boot tools,
              host tools, and existing outputs. No network, no build.
  --boot      Run the M3A Linux handoff on the attached N104 (device day).
              First verifies out/kernel/ against SHA256SUMS and the current
              pins; run scripts/build.sh kernel if it is missing or stale.
              Then fetches or checks the pinned Orchard CLI v0.4.57, Orchard
              data b4ed403, and m1n1 Mach-O, and gives m1n1 the built Image,
              t8030-n104.dtb, initramfs, and bootargs over the ibss route.
              No container engine is needed. The phone must be in DFU mode
              and entered by the external usbliter8 RP2350 board. Stop rules:
              lab/m3-runbook.md.

Exit codes: 0 ok, 2 blocked (missing pin, tool, output, or config check),
10 device or USB failure from orchard (unsupported host or no device),
3 no device, 5 device not in pwned DFU mode in time.
EOF
}

die() { echo "ERROR: $*" >&2; exit 2; }
say() { echo "[kernel] $*"; }

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    else
        die "no sha256sum or shasum on PATH"
    fi
}

static_checks() {
    python3 scripts/verify_repo.py
    python3 scripts/verify_pins.py --require
    python3 scripts/verify_boot_pins.py
    python3 scripts/verify_blobs.py
}

platform() {
    local os arch
    os="$(uname -s)"
    arch="$(uname -m)"
    case "$os:$arch" in
        Linux:x86_64)  ASSET="orchard-linux-x86_64";  ASSET_SHA="$SHA_LINUX_X86_64" ;;
        Linux:aarch64|Linux:arm64) ASSET="orchard-linux-aarch64"; ASSET_SHA="$SHA_LINUX_AARCH64" ;;
        Darwin:*)      ASSET="orchard-macos";         ASSET_SHA="$SHA_MACOS" ;;
        *) die "unsupported host: $os $arch (Linux x86_64/aarch64 or macOS)" ;;
    esac
}

ensure_orchard() {
    mkdir -p "$TOOLS"
    if [[ -f "$ORCHARD_BIN" && "$(sha256_of "$ORCHARD_BIN")" == "$ASSET_SHA" ]]; then
        :
    else
        say "fetching pinned orchard CLI $ORCHARD_TOOLS_VERSION ($ASSET)"
        rm -f "$ORCHARD_BIN"
        curl -fsSL --max-time 180 -o "$ORCHARD_BIN" \
            "https://github.com/OrchardLinux/tools/releases/download/$ORCHARD_TOOLS_VERSION/$ASSET" \
            || die "download failed: orchard CLI $ORCHARD_TOOLS_VERSION"
    fi
    local actual
    actual="$(sha256_of "$ORCHARD_BIN")"
    [[ "$actual" == "$ASSET_SHA" ]] || die "orchard CLI sha256 mismatch: $actual"
    chmod +x "$ORCHARD_BIN"
    local version
    version="$("$ORCHARD_BIN" --version 2>&1 | head -n 1)"
    [[ "$version" == "$ORCHARD_TOOLS_VERSION_TEXT" ]] \
        || die "unexpected orchard version: '$version' (expected '$ORCHARD_TOOLS_VERSION_TEXT')"
}

macho_ok() {
    python3 - "$1" <<'PY'
import struct, sys
head = open(sys.argv[1], "rb").read(8)
if len(head) < 8:
    raise SystemExit(1)
magic, cputype = struct.unpack("<II", head)
raise SystemExit(0 if (magic == 0xFEEDFACF and cputype == 0x0100000C) else 1)
PY
}

ensure_m1n1() {
    mkdir -p "$TOOLS"
    if [[ -f "$M1N1_MACHO" && "$(sha256_of "$M1N1_MACHO")" == "$M1N1_SHA256" ]]; then
        :
    else
        say "fetching pinned m1n1 Mach-O $M1N1_ASSET ($ORCHARD_BUILD_TAG)"
        rm -f "$M1N1_MACHO"
        curl -fsSL --max-time 180 -o "$M1N1_MACHO" "$M1N1_URL" \
            || die "download failed: $M1N1_ASSET $ORCHARD_BUILD_TAG"
    fi
    local actual size
    actual="$(sha256_of "$M1N1_MACHO")"
    [[ "$actual" == "$M1N1_SHA256" ]] || die "m1n1 Mach-O sha256 mismatch: $actual"
    size="$(wc -c < "$M1N1_MACHO" | tr -d ' ')"
    [[ "$size" == "$M1N1_BYTES" ]] || die "m1n1 Mach-O size mismatch: $size (expected $M1N1_BYTES)"
    macho_ok "$M1N1_MACHO" || die "m1n1 file is not a 64-bit arm64 Mach-O: $M1N1_MACHO"
}

detect_engine() {
    if command -v podman >/dev/null 2>&1; then
        ENGINE="podman"
    elif command -v docker >/dev/null 2>&1; then
        ENGINE="docker"
    else
        die "no toolchain host: install Podman or Docker; the M3 kernel builds only in the pinned clang-19 toolchain container ($TOOLCHAIN_TAG)"
    fi
}

require_engine() {
    detect_engine
    "$ENGINE" info >/dev/null 2>&1 \
        || die "$ENGINE is installed but not usable; start it or fix permissions, then retry"
}

check_disk() {
    local avail_kb
    avail_kb="$(df -Pk "$ROOT" 2>/dev/null | awk 'NR==2 {print $4}')"
    if [[ "$avail_kb" =~ ^[0-9]+$ ]] && (( avail_kb < 8 * 1024 * 1024 )); then
        die "less than 8 GiB free at $ROOT; the kernel source and build need more"
    fi
}

ensure_pinned_git() { # URL COMMIT DIR NAME
    local url="$1" commit="$2" dir="$3" name="$4"
    if [[ -d "$dir/.git" ]] && [[ "$(git -C "$dir" rev-parse HEAD 2>/dev/null || true)" == "$commit" ]]; then
        return 0
    fi
    say "fetching pinned $name $commit"
    rm -rf "$dir"
    mkdir -p "$dir"
    git -C "$dir" init -q
    git -C "$dir" remote add origin "$url"
    git -C "$dir" fetch -q --depth 1 origin "$commit"
    git -C "$dir" checkout -q FETCH_HEAD
    local head
    head="$(git -C "$dir" rev-parse HEAD)"
    [[ "$head" == "$commit" ]] || die "$name commit mismatch: $head"
}

ensure_linux() {
    ensure_pinned_git "$LINUX_URL" "$LINUX_COMMIT" "$SRC" "OrchardLinux/linux"
    local makefile="$SRC/Makefile"
    grep -qx 'VERSION = 7' "$makefile" && grep -qx 'PATCHLEVEL = 4' "$makefile" && grep -qx 'SUBLEVEL = 0' "$makefile" \
        || die "kernel source is not Linux $LINUX_VERSION"
    local defconfig="$SRC/arch/$ARCH/configs/$DEFCONFIG"
    [[ -f "$defconfig" ]] || die "defconfig missing at pinned commit: $DEFCONFIG"
    [[ "$(sha256_of "$defconfig")" == "$DEFCONFIG_SHA256" ]] || die "defconfig sha256 mismatch for $DEFCONFIG"
    [[ -f "$SRC/arch/arm64/boot/dts/apple/$DTB_NAME.dts" ]] || die "DTB source missing at pinned commit: $DTB_NAME.dts"
}

busybox_ok() {
    python3 - "$1" <<'PY'
import struct, sys
blob = open(sys.argv[1], "rb").read()
if blob[:4] != b"\x7fELF" or blob[4] != 2 or blob[5] != 1:
    raise SystemExit("not a little-endian ELF64")
if struct.unpack("<H", blob[18:20])[0] != 183:
    raise SystemExit("not AArch64 (e_machine 183)")
phoff = struct.unpack("<Q", blob[32:40])[0]
phentsize, phnum = struct.unpack("<HH", blob[54:58])
loads = 0
for index in range(phnum):
    off = phoff + index * phentsize
    p_type = struct.unpack("<I", blob[off : off + 4])[0]
    if p_type == 3:
        raise SystemExit("not static (has PT_INTERP)")
    if p_type == 1:
        p_align = struct.unpack("<Q", blob[off + 48 : off + 56])[0]
        if p_align < 0x4000:
            raise SystemExit(f"PT_LOAD p_align {p_align:#x} is below 16 KiB")
        loads += 1
if loads == 0:
    raise SystemExit("no PT_LOAD segment")
PY
}

ensure_busybox() {
    mkdir -p "$TOOLS"
    local archive="$TOOLS/tool-components.tar.gz"
    if [[ -f "$archive" && "$(sha256_of "$archive")" == "$TOOL_COMPONENTS_SHA256" ]]; then
        :
    else
        say "fetching pinned tool-components.tar.gz ($ORCHARD_BUILD_TAG)"
        rm -f "$archive"
        curl -fsSL --max-time 240 -o "$archive" "$TOOL_COMPONENTS_URL" \
            || die "download failed: tool-components.tar.gz"
    fi
    [[ "$(sha256_of "$archive")" == "$TOOL_COMPONENTS_SHA256" ]] \
        || die "tool-components.tar.gz sha256 mismatch: $(sha256_of "$archive")"
    if [[ ! -f "$BUSYBOX" || "$(sha256_of "$BUSYBOX")" != "$BUSYBOX_SHA256" ]]; then
        rm -rf "$TOOLS/extract"
        mkdir -p "$TOOLS/extract"
        tar -xzf "$archive" -C "$TOOLS/extract" components/boot/busybox \
            || die "cannot extract busybox from tool-components.tar.gz"
        mv "$TOOLS/extract/components/boot/busybox" "$BUSYBOX"
        rm -rf "$TOOLS/extract"
    fi
    [[ "$(sha256_of "$BUSYBOX")" == "$BUSYBOX_SHA256" ]] \
        || die "busybox sha256 mismatch: $(sha256_of "$BUSYBOX")"
    [[ "$(wc -c < "$BUSYBOX" | tr -d ' ')" == "$BUSYBOX_BYTES" ]] \
        || die "busybox size mismatch"
    busybox_ok "$BUSYBOX" \
        || die "busybox is not a static AArch64 ELF64 with >= 16 KiB PT_LOAD alignment"
}

selinux_on() {
    [[ -d /sys/fs/selinux ]] && [[ "$(cat /sys/fs/selinux/enforce 2>/dev/null || echo 0)" == "1" ]]
}

volume() { # HOST DEST [ro]
    local host="$1" dest="$2" ro="${3:-}" opts=""
    [[ -n "$ro" ]] && opts="ro"
    if [[ "$ENGINE" == "podman" ]] && selinux_on; then
        opts="${opts:+$opts,}z"
    fi
    printf '%s:%s%s\n' "$host" "$dest" "${opts:+:$opts}"
}

ensure_toolchain() {
    ensure_pinned_git "$ORCHARD_DATA_URL" "$ORCHARD_DATA_COMMIT" "$ORCHARD_DATA" "OrchardLinux/orchard"
    rm -rf "$TOOLCHAIN_CTX"
    mkdir -p "$TOOLCHAIN_CTX"
    cp "$ORCHARD_DATA/kernel/Containerfile" "$ORCHARD_DATA/kernel/install-toolchain" "$TOOLCHAIN_CTX/"
    chmod +x "$TOOLCHAIN_CTX/install-toolchain"
    say "building pinned toolchain image $TOOLCHAIN_TAG (Debian bookworm, clang-19)"
    "$ENGINE" build -f "$TOOLCHAIN_CTX/Containerfile" -t "$TOOLCHAIN_TAG" "$TOOLCHAIN_CTX" \
        || die "could not build the toolchain image from the pinned Containerfile"
    TOOLCHAIN_CC="$("$ENGINE" run --rm "$TOOLCHAIN_TAG" clang-19 --version 2>&1 | head -n 1)"
    [[ "$TOOLCHAIN_CC" == *"clang version 19."* ]] \
        || die "toolchain compiler is not clang 19: $TOOLCHAIN_CC"
    "$ENGINE" run --rm "$TOOLCHAIN_TAG" bash -euc \
        'ld.lld-19 --version >/dev/null && make --version >/dev/null && dtc --version >/dev/null && bc --version >/dev/null' \
        || die "toolchain image is missing a kernel build tool (ld.lld-19, make, dtc, bc)"
    TOOLCHAIN_IMAGE_ID="$("$ENGINE" image inspect --format '{{.Id}}' "$TOOLCHAIN_TAG" 2>/dev/null || echo unknown)"
}

src_is_case_insensitive() {
    [[ -e "$SRC/Makefile" && -e "$SRC/mAkEfIlE" ]]
}

build_kernel() {
    rm -rf "$BUILD"
    mkdir -p "$BUILD"
    local jobs="${KERNEL_JOBS:-$(nproc)}"
    local args=(run --rm -e HOME=/tmp -e "KERNEL_JOBS=$jobs")
    if [[ "$ENGINE" == "docker" && "$(id -u)" != "0" ]]; then
        args+=(--user "$(id -u):$(id -g)")
    fi
    local container_src="/src"
    local use_case_stage="0"
    if src_is_case_insensitive; then
        # Stage commit HEAD into container overlayfs so case-colliding Linux files stay distinct.
        args+=(-v "$(volume "$SRC" /host-src ro)")
        container_src="/tmp/src"
        use_case_stage="1"
        say "host source filesystem is case-insensitive; staging $LINUX_COMMIT into container $container_src"
    else
        args+=(-v "$(volume "$SRC" /src ro)")
    fi
    args+=(-v "$(volume "$BUILD" /out)" -w /work)
    say "building Linux $LINUX_VERSION for $PLATFORM ($DTB_NAME DTB), jobs=$jobs"
    "$ENGINE" "${args[@]}" "$TOOLCHAIN_TAG" bash -euc '
        set -o pipefail
        defconfig="$1"
        localversion="$2"
        commit="$3"
        src_dir="$4"
        use_stage="$5"
        if [[ "$use_stage" == "1" ]]; then
            rm -rf "$src_dir"
            mkdir -p "$src_dir"
            git -c safe.directory=/host-src -C /host-src archive "$commit" | tar -xf - -C "$src_dir"
        fi
        make -C "$src_dir" O=/out LLVM=-19 ARCH=arm64 "$defconfig"
        make -C "$src_dir" O=/out -j"${KERNEL_JOBS:-$(nproc)}" LLVM=-19 ARCH=arm64 \
            LOCALVERSION="$localversion" DTC_FLAGS=-@ Image.gz dtbs
    ' bash "$DEFCONFIG" "$KERNEL_LOCALVERSION" "$LINUX_COMMIT" "$container_src" "$use_case_stage" \
        || die "kernel build failed in the toolchain container"
    [[ -s "$BUILD/arch/$ARCH/boot/Image.gz" ]] || die "kernel build made no arch/$ARCH/boot/Image.gz"
    [[ -s "$BUILD/$DTB_REL" ]] || die "kernel build made no $DTB_NAME.dtb"
    [[ -s "$BUILD/.config" ]] || die "kernel build made no .config"
}

check_config() {
    local config="$BUILD/.config"
    local want
    for want in \
        CONFIG_ARM64_16K_PAGES=y \
        CONFIG_DRM_SIMPLEDRM=y \
        CONFIG_USB_DWC3=y \
        CONFIG_USB_GADGET=y \
        CONFIG_USB_CONFIGFS=y \
        CONFIG_USB_CONFIGFS_ACM=y; do
        grep -qxF "$want" "$config" || die "kernel config lacks $want"
    done
    grep -qxF '# CONFIG_ARM64_PTR_AUTH is not set' "$config" || die "kernel config enables ARM64_PTR_AUTH"
    grep -qxF '# CONFIG_ARM64_BTI is not set' "$config" || die "kernel config enables ARM64_BTI"
}

build_initramfs() {
    rm -rf "$INITRAMFS_ROOT"
    mkdir -p "$INITRAMFS_ROOT/bin" "$INITRAMFS_ROOT/dev" "$INITRAMFS_ROOT/proc" \
        "$INITRAMFS_ROOT/sys" "$INITRAMFS_ROOT/run" "$INITRAMFS_ROOT/tmp" \
        "$INITRAMFS_ROOT/etc" "$INITRAMFS_ROOT/root"
    cp "$BUSYBOX" "$INITRAMFS_ROOT/bin/busybox"
    chmod 0755 "$INITRAMFS_ROOT/bin/busybox"
    cp kernel/initramfs/init "$INITRAMFS_ROOT/init"
    chmod 0755 "$INITRAMFS_ROOT/init"
    ln -s busybox "$INITRAMFS_ROOT/bin/sh"
    printf 'n104-m3a\n' > "$INITRAMFS_ROOT/etc/hostname"
    rm -f "$WORK/initramfs.cpio.gz"
    python3 scripts/mk_initramfs.py --root "$INITRAMFS_ROOT" --output "$WORK/initramfs.cpio.gz" \
        || die "initramfs build failed"
}

stage_outputs() {
    rm -rf "$STAGE"
    mkdir -p "$STAGE"
    python3 - "$BUILD/arch/$ARCH/boot/Image.gz" "$STAGE/Image" <<'PY' || die "cannot decompress Image.gz"
import gzip, shutil, sys
with gzip.open(sys.argv[1], "rb") as src, open(sys.argv[2], "wb") as dst:
    shutil.copyfileobj(src, dst, 1 << 20)
PY
    cp "$BUILD/$DTB_REL" "$STAGE/$DTB_NAME.dtb"
    python3 - "$STAGE/$DTB_NAME.dtb" "$DTB_TOKEN" <<'PY' || die "DTB check failed"
import sys
blob = open(sys.argv[1], "rb").read()
if len(blob) < 40 or blob[:4] != b"\xd0\x0d\xfe\xed":
    raise SystemExit("DTB has no FDT magic")
if sys.argv[2].encode() not in blob:
    raise SystemExit(f"DTB has no {sys.argv[2]} string")
PY
    python3 - "$BUILD/.config" "$STAGE/config.gz" <<'PY' || die "cannot write config.gz"
import gzip, sys
raw = open(sys.argv[1], "rb").read()
with open(sys.argv[2], "wb") as handle:
    with gzip.GzipFile(fileobj=handle, mode="wb", compresslevel=9, filename="", mtime=0) as out:
        out.write(raw)
PY
    cp "$WORK/initramfs.cpio.gz" "$STAGE/initramfs.cpio.gz"
    local bootargs
    bootargs="$(tr -d '\r\n' < kernel/bootargs.txt)"
    [[ -n "$bootargs" ]] || die "kernel/bootargs.txt is empty"
    printf '%s\n' "$bootargs" > "$STAGE/bootargs.txt"
    [[ -s "$STAGE/Image" ]] || die "Image is empty"
    [[ -s "$STAGE/initramfs.cpio.gz" ]] || die "initramfs.cpio.gz is empty"
}

publish() {
    rm -rf "$OUT"
    mkdir -p "$OUT"
    python3 scripts/hash_tree.py "$STAGE" --output "$OUT/SHA256SUMS" >/dev/null
    python3 scripts/hash_tree.py "$STAGE" --compare "$OUT/SHA256SUMS" >/dev/null \
        || die "output hash check failed"
    cp "$STAGE/"* "$OUT/"
    {
        echo "M3 kernel build"
        echo "built (UTC): $(date -u +%Y-%m-%dT%H:%M:%SZ)"
        echo "linux: $LINUX_VERSION commit $LINUX_COMMIT"
        echo "defconfig: $DEFCONFIG sha256 $DEFCONFIG_SHA256"
        echo "localversion: $KERNEL_LOCALVERSION"
        echo "dtb: $DTB_NAME (token $DTB_TOKEN)"
        echo "toolchain: $TOOLCHAIN_TAG ($ENGINE), image id ${TOOLCHAIN_IMAGE_ID:-unknown}"
        echo "compiler: ${TOOLCHAIN_CC:-unknown}"
        echo "busybox: sha256 $BUSYBOX_SHA256 ($BUSYBOX_BYTES bytes, from tool-components.tar.gz $ORCHARD_BUILD_TAG sha256 $TOOL_COMPONENTS_SHA256)"
        echo "initramfs: scripts/mk_initramfs.py + kernel/initramfs/init"
        echo "bootargs: $(cat "$STAGE/bootargs.txt")"
        echo "files:"
        sed 's/^/  /' "$OUT/SHA256SUMS"
    } > "$OUT/build-info.txt"
}

outputs_ok() {
    python3 - "$OUT" <<'PY'
import hashlib, sys
from pathlib import Path
out = Path(sys.argv[1])
manifest = out / "SHA256SUMS"
lines = manifest.read_text(encoding="utf-8").splitlines()
if not lines or lines[0] != "# hash_tree v1":
    raise SystemExit(1)
for line in lines[1:]:
    if not line.strip():
        continue
    digest, sep, name = line.partition("  ")
    if not sep:
        raise SystemExit(1)
    path = out / name
    if not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise SystemExit(1)
PY
}

require_outputs() {
    local f
    for f in SHA256SUMS Image "$DTB_NAME.dtb" config.gz initramfs.cpio.gz bootargs.txt build-info.txt; do
        [[ -s "$OUT/$f" ]] || die "out/kernel/$f is missing; run scripts/build.sh kernel first"
    done
    outputs_ok || die "out/kernel does not match out/kernel/SHA256SUMS; run scripts/build.sh kernel again"
    grep -qxF "linux: $LINUX_VERSION commit $LINUX_COMMIT" "$OUT/build-info.txt" \
        || die "out/kernel was built with a different Linux pin; run scripts/build.sh kernel again"
    grep -qxF "defconfig: $DEFCONFIG sha256 $DEFCONFIG_SHA256" "$OUT/build-info.txt" \
        || die "out/kernel was built with a different defconfig pin; run scripts/build.sh kernel again"
    grep -qF "busybox: sha256 $BUSYBOX_SHA256" "$OUT/build-info.txt" \
        || die "out/kernel was built with a different BusyBox pin; run scripts/build.sh kernel again"
    python3 - "$OUT/$DTB_NAME.dtb" "$DTB_TOKEN" <<'PY' || die "out/kernel/$DTB_NAME.dtb is not an N104 DTB"
import sys
blob = open(sys.argv[1], "rb").read()
if len(blob) < 40 or blob[:4] != b"\xd0\x0d\xfe\xed":
    raise SystemExit("DTB has no FDT magic")
if sys.argv[2].encode() not in blob:
    raise SystemExit(f"DTB has no {sys.argv[2]} string")
PY
    BOOTARGS="$(tr -d '\r\n' < "$OUT/bootargs.txt")"
    [[ -n "$BOOTARGS" ]] || die "out/kernel/bootargs.txt is empty"
    local expected
    expected="$(tr -d '\r\n' < kernel/bootargs.txt)"
    [[ "$BOOTARGS" == "$expected" ]] \
        || die "out/kernel/bootargs.txt differs from kernel/bootargs.txt; run scripts/build.sh kernel again"
}

boot_device() {
    mkdir -p "$CACHE"
    say "orchard CLI: $ORCHARD_TOOLS_VERSION_TEXT ($ASSET sha256 $ASSET_SHA)"
    say "orchard data: $ORCHARD_DATA_COMMIT"
    say "m1n1: pinned Mach-O $M1N1_ASSET ($ORCHARD_BUILD_TAG, sha256 $M1N1_SHA256)"
    say "note: orchard run still looks up its newest dev build for the published m1n1-idevice.macho; with --m1n1 given, the bytes sent are this pinned file"
    say "bootargs: $BOOTARGS"
    say "M3A handoff: waiting for the N104 in pwned DFU mode (usbliter8 board)"
    say "if no device appears, check DFU steps, RP2350 board, and the short Lightning-to-USB-A cable"
    set +e
    ORCHARD_PWNED_DFU_SECONDS="${ORCHARD_PWNED_DFU_SECONDS:-600}" \
        "$ORCHARD_BIN" --data "$ORCHARD_DATA" --cache "$CACHE" run --boot ibss --device "$BOARD" \
        --m1n1 "$M1N1_MACHO" \
        --kernel "$OUT/Image" \
        --dtb "$OUT/$DTB_NAME.dtb" \
        --initramfs "$OUT/initramfs.cpio.gz" \
        --bootargs "$BOOTARGS"
    local rc=$?
    set -e
    if [[ "$rc" -ne 0 ]]; then
        echo "ERROR: orchard run exited $rc (10 = unsupported/USB, 3 = no device, 5 = device not in pwned DFU in time)" >&2
        echo "Run logs: ${XDG_CACHE_HOME:-$HOME/.cache}/orchard/logs/ (and $CACHE/logs/ if present)" >&2
        exit "$rc"
    fi
    say "M3A handoff sent. Capture the USB serial shell (115200 8N1), run the 30-minute soak, then power-cycle and confirm stock iOS boots."
}

check_state() {
    echo "host: $(uname -s) $(uname -m)"
    if command -v podman >/dev/null 2>&1; then
        echo "container engine: podman at $(command -v podman)"
    elif command -v docker >/dev/null 2>&1; then
        echo "container engine: docker at $(command -v docker)"
    else
        echo "container engine: missing (Podman or Docker needed for $TOOLCHAIN_TAG)"
    fi
    local tool
    for tool in python3 git curl tar; do
        if command -v "$tool" >/dev/null 2>&1; then
            echo "host tool $tool: ok ($(command -v "$tool"))"
        else
            echo "host tool $tool: missing"
        fi
    done
    if [[ -d "$SRC/.git" ]]; then
        echo "linux source: $(git -C "$SRC" rev-parse HEAD 2>/dev/null || echo unreadable)"
    else
        echo "linux source: not fetched yet ($SRC)"
    fi
    if [[ -d "$ORCHARD_DATA/.git" ]]; then
        echo "orchard data: $(git -C "$ORCHARD_DATA" rev-parse HEAD 2>/dev/null || echo unreadable)"
    else
        echo "orchard data: not fetched yet ($ORCHARD_DATA)"
    fi
    if [[ -f "$BUSYBOX" ]]; then
        if [[ "$(sha256_of "$BUSYBOX")" == "$BUSYBOX_SHA256" ]]; then
            echo "busybox: ok ($BUSYBOX_SHA256)"
        else
            echo "busybox: sha256 mismatch"
        fi
    else
        echo "busybox: not fetched yet ($BUSYBOX)"
    fi
    local asset_sha=""
    case "$(uname -s):$(uname -m)" in
        Linux:x86_64) asset_sha="$SHA_LINUX_X86_64" ;;
        Linux:aarch64|Linux:arm64) asset_sha="$SHA_LINUX_AARCH64" ;;
        Darwin:*) asset_sha="$SHA_MACOS" ;;
    esac
    if [[ -f "$ORCHARD_BIN" ]]; then
        if [[ -z "$asset_sha" ]]; then
            echo "orchard CLI: unsupported host; cannot check the asset hash"
        elif [[ "$(sha256_of "$ORCHARD_BIN")" == "$asset_sha" ]]; then
            echo "orchard CLI: ok ($("$ORCHARD_BIN" --version 2>&1 | head -n 1))"
        else
            echo "orchard CLI: sha256 mismatch"
        fi
    else
        echo "orchard CLI: not fetched yet ($ORCHARD_BIN)"
    fi
    if [[ -f "$M1N1_MACHO" ]]; then
        if [[ "$(sha256_of "$M1N1_MACHO")" == "$M1N1_SHA256" ]]; then
            echo "m1n1 Mach-O: ok ($M1N1_ASSET $ORCHARD_BUILD_TAG)"
        else
            echo "m1n1 Mach-O: sha256 mismatch"
        fi
    else
        echo "m1n1 Mach-O: not fetched yet ($M1N1_MACHO)"
    fi
    if [[ -f "$OUT/SHA256SUMS" && -f "$OUT/build-info.txt" ]]; then
        if outputs_ok; then
            echo "outputs: ok ($OUT)"
        else
            echo "outputs: do not match out/kernel/SHA256SUMS"
        fi
    else
        echo "outputs: not built yet ($OUT)"
    fi
}

MODE="build"
for arg in "$@"; do
    case "$arg" in
        --build|--prepare) MODE="build" ;;
        --check)   MODE="check" ;;
        --boot)    MODE="boot" ;;
        -h|--help) usage; exit 0 ;;
        *) echo "ERROR: unknown option: $arg" >&2; usage >&2; exit 64 ;;
    esac
done

static_checks

if [[ "$MODE" == "check" ]]; then
    check_state
    exit 0
fi

if [[ "$MODE" == "boot" ]]; then
    require_outputs
    platform
    ensure_orchard
    ensure_pinned_git "$ORCHARD_DATA_URL" "$ORCHARD_DATA_COMMIT" "$ORCHARD_DATA" "OrchardLinux/orchard"
    ensure_m1n1
    boot_device
    exit 0
fi

require_engine
check_disk
ensure_toolchain
ensure_linux
ensure_busybox
build_kernel
check_config
build_initramfs
stage_outputs
publish

say "outputs ready: $OUT"
say "build info: $OUT/build-info.txt"
cat "$OUT/SHA256SUMS"
echo
echo "Device day:"
echo "  1. Read lab/m3-runbook.md and check the stop rules."
echo "  2. Build the kernel outputs on the build host: scripts/build.sh kernel"
echo "  3. With the N104 in DFU and the RP2350 board attached: build-drivers/kernel.sh --boot"
