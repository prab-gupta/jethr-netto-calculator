#!/usr/bin/env bash
# Pinned M3 kernel build driver for the iPhone 11 (N104 / A13).
#
# Default (build): build Linux 7.4.0 for apple-16k with the upstream N104
#   defconfig and DTB in the pinned clang-19 toolchain container, package the
#   M3A initramfs, and write out/kernel/ with SHA256SUMS. Fails closed when
#   the container toolchain is not available.
# --check: run the static checks and report pinned inputs and host tools.
#   No network and no build.
#
# Pins live in manifests/upstreams.json and docs/07-decisions.md (D-006).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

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

ORCHARD_DATA_URL="https://github.com/OrchardLinux/orchard.git"
ORCHARD_DATA_COMMIT="b4ed40327ba58154fc692c851d601994080092a2"
ORCHARD_BUILD_TAG="dev-20261225.2229"
TOOL_COMPONENTS_URL="https://github.com/OrchardLinux/orchard/releases/download/$ORCHARD_BUILD_TAG/tool-components.tar.gz"
TOOL_COMPONENTS_SHA256="30e051ef4c0dd5a95b8e78338dbec493afefd7b66e70401fd2a7cffa1c2c0fbd"
BUSYBOX_SHA256="61781806ad3650b0b9d2b3fc6971e2bffdca967af1a95375abd0578bafff14fb"
BUSYBOX_BYTES=1846504
TOOLCHAIN_TAG="a13-kernel-toolchain:b4ed403"

OUT="$ROOT/out/kernel"
WORK="$ROOT/out/kernel-work"
SRC="$WORK/linux-src"
BUILD="$WORK/build"
ORCHARD_DATA="$WORK/orchard-data"
TOOLCHAIN_CTX="$WORK/toolchain"
TOOLS="$WORK/tools"
BUSYBOX="$TOOLS/busybox"
INITRAMFS_ROOT="$WORK/initramfs-root"
STAGE="$WORK/payload"

ENGINE=""
TOOLCHAIN_CC=""
TOOLCHAIN_IMAGE_ID=""

usage() {
    cat <<'EOF'
Usage: build-drivers/kernel.sh [--build | --check]

  --build     Build the M3 kernel outputs in out/kernel/ (default):
              Image, t8030-n104.dtb, config.gz, initramfs.cpio.gz,
              bootargs.txt, SHA256SUMS, build-info.txt.
              Needs Podman or Docker for the pinned clang-19 toolchain
              container, plus network for the pinned fetches (Linux source,
              Orchard data, tool-components.tar.gz).
              Does not touch any device or any storage on the phone.
  --check     Run the static checks and report pinned inputs, host tools,
              and existing outputs. No network, no build.

Exit codes: 0 ok, 2 blocked (missing toolchain, pin, or output check failed).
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
    python3 scripts/verify_blobs.py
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
    "$ENGINE" build -t "$TOOLCHAIN_TAG" "$TOOLCHAIN_CTX" \
        || die "could not build the toolchain image from the pinned Containerfile"
    TOOLCHAIN_CC="$("$ENGINE" run --rm "$TOOLCHAIN_TAG" clang-19 --version 2>&1 | head -n 1)"
    [[ "$TOOLCHAIN_CC" == *"clang version 19."* ]] \
        || die "toolchain compiler is not clang 19: $TOOLCHAIN_CC"
    "$ENGINE" run --rm "$TOOLCHAIN_TAG" bash -euc \
        'ld.lld-19 --version >/dev/null && make --version >/dev/null && dtc --version >/dev/null && bc --version >/dev/null' \
        || die "toolchain image is missing a kernel build tool (ld.lld-19, make, dtc, bc)"
    TOOLCHAIN_IMAGE_ID="$("$ENGINE" image inspect --format '{{.Id}}' "$TOOLCHAIN_TAG" 2>/dev/null || echo unknown)"
}

build_kernel() {
    rm -rf "$BUILD"
    mkdir -p "$BUILD"
    local jobs="${KERNEL_JOBS:-$(nproc)}"
    local args=(run --rm -e HOME=/tmp -e "KERNEL_JOBS=$jobs")
    if [[ "$ENGINE" == "docker" && "$(id -u)" != "0" ]]; then
        args+=(--user "$(id -u):$(id -g)")
    fi
    args+=(-v "$(volume "$SRC" /src ro)" -v "$(volume "$BUILD" /out)" -w /work)
    say "building Linux $LINUX_VERSION for $PLATFORM ($DTB_NAME DTB), jobs=$jobs"
    "$ENGINE" "${args[@]}" "$TOOLCHAIN_TAG" bash -euc '
        make -C /src O=/out LLVM=-19 ARCH=arm64 "$1"
        make -C /src O=/out -j"${KERNEL_JOBS:-$(nproc)}" LLVM=-19 ARCH=arm64 \
            LOCALVERSION="$2" DTC_FLAGS=-@ Image.gz dtbs
    ' bash "$DEFCONFIG" "$KERNEL_LOCALVERSION" \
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
        -h|--help) usage; exit 0 ;;
        *) echo "ERROR: unknown option: $arg" >&2; usage >&2; exit 64 ;;
    esac
done

static_checks

if [[ "$MODE" == "check" ]]; then
    check_state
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
