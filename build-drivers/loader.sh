#!/usr/bin/env bash
# Pinned M2 loader driver for the iPhone 11 (N104 / A13).
#
# Default (prepare): fetch the pinned Orchard CLI and data, build the N104
#   iboot boot set from Apple's 18.6.2 / 22G100 files, write out/loader/payload
#   and out/loader/SHA256SUMS. No device is touched.
# --check: run the static checks and report what is present. No network.
# --boot:  prepare, then start m1n1 on the connected N104 in pwned DFU mode
#   (usbliter8 board) with `orchard run --bare --boot ibss`.
#
# Pins live in manifests/upstreams.json and docs/07-decisions.md.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# --- pins -------------------------------------------------------------------
ORCHARD_TOOLS_VERSION="v0.4.57"
ORCHARD_TOOLS_COMMIT="64eead0d120bf3f1c2779ed0c4df582ea017a6e7"
ORCHARD_TOOLS_VERSION_TEXT="orchard 0.4.57 (64eead0d120b)"
ORCHARD_DATA_COMMIT="b4ed40327ba58154fc692c851d601994080092a2"
ORCHARD_DATA_URL="https://github.com/OrchardLinux/orchard.git"
# Pinned m1n1 Mach-O for the ibss route, from the Orchard build that matches
# the pinned data commit (dev-20261225.2229: orchard b4ed403, m1n1 5d9b9a0).
ORCHARD_BUILD_TAG="dev-20261225.2229"
M1N1_ASSET="m1n1-idevice.macho"
M1N1_URL="https://github.com/OrchardLinux/orchard/releases/download/$ORCHARD_BUILD_TAG/$M1N1_ASSET"
M1N1_SHA256="211c6ac268ecc7ec9661a49c7fa20345fdb7e5557269076c77a8281896eaa7a4"
M1N1_BYTES=1114112
BOARD="n104"
CHAIN="iboot"
IPSW_EXPECT="18.6.2 (22G100)"
PAYLOAD_FILES=(ibss.img4 ibss.raw devicetree.img4 trustcache.img4 im4m.der)

# SHA-256 of the orchard CLI release assets for v0.4.57.
SHA_LINUX_X86_64="2140d570253d3780d9f187b54b9996364d890a10f3afb04044e208fad6e3acfc"
SHA_LINUX_AARCH64="0c16e26960cc3a0e90ffba0268bed60470623d14817ded37515b7e025f90f2e0"
SHA_MACOS="e32e298d4a4f0f05fa72db3c9d92004180d5a0725b84b92923fc14a15f72cce9"

WORK="$ROOT/out/loader/work"
TOOLS="$WORK/tools"
ORCHARD_BIN="$TOOLS/orchard"
M1N1_MACHO="$TOOLS/$M1N1_ASSET"
DATA="$WORK/orchard-data"
CACHE="$WORK/cache"
FW_BUILD="$WORK/fw-build"
PAYLOAD="$ROOT/out/loader/payload"
SUMS="$ROOT/out/loader/SHA256SUMS"
BUILD_INFO="$ROOT/out/loader/build-info.txt"

usage() {
    cat <<'EOF'
Usage: build-drivers/loader.sh [--prepare | --check | --boot]

  --prepare   Build the pinned M2 payload in out/loader/payload (default).
              Also fetches the pinned m1n1 Mach-O for --boot. Needs network
              for the pinned fetches (Orchard CLI release, Orchard data
              commit, m1n1-idevice.macho from dev-20261225.2229, Apple
              18.6.2 / 22G100 byte ranges). Does not touch any device.
  --check     Run the static checks and report the state of the pinned
              tool, data, and payload. No network, no build.
  --boot      Prepare the payload, then run the M2 handoff on the attached
              N104: start m1n1 alone from pwned DFU mode over the ibss route.
              The phone must be in DFU mode and entered by the external
              usbliter8 RP2350 board. Stop rules: lab/m2-runbook.md.

Exit codes: 0 ok, 2 blocked (missing pin, tool, or output check failed),
10 device or USB failure from orchard (unsupported host or no device).
EOF
}

die() { echo "ERROR: $*" >&2; exit 2; }
say() { echo "[loader] $*"; }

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
    if [[ ! -x scripts/build.sh || ! -x scripts/host-doctor.sh ]]; then
        die "scripts are not executable in this checkout"
    fi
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

ensure_data() {
    if [[ -d "$DATA/.git" ]] && [[ "$(git -C "$DATA" rev-parse HEAD 2>/dev/null || true)" == "$ORCHARD_DATA_COMMIT" ]]; then
        return 0
    fi
    say "fetching pinned orchard data $ORCHARD_DATA_COMMIT"
    rm -rf "$DATA"
    mkdir -p "$DATA"
    git -C "$DATA" init -q
    git -C "$DATA" remote add origin "$ORCHARD_DATA_URL"
    git -C "$DATA" fetch -q --depth 1 origin "$ORCHARD_DATA_COMMIT"
    git -C "$DATA" checkout -q FETCH_HEAD
    local head
    head="$(git -C "$DATA" rev-parse HEAD)"
    [[ "$head" == "$ORCHARD_DATA_COMMIT" ]] || die "orchard data commit mismatch: $head"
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

im4m_args() {
    # Schema checked by scripts/verify_blobs.py before this runs: top-level
    # "schema": 1, "policy", and "blobs" (list of entries). An entry with
    # role == "im4m" points at external/blobs/<path>.
    IM4M_ARGS=()
    IM4M_DEFAULT=1
    IM4M_SOURCE="orchard pinned chip manifest (0x8015 for 0x8030, sha256 f60f1a7e963a6b42ee534fc8ebafd4eb6e16762e647fe38aa3a7b87da0fc3479)"
    if [[ -n "${IM4M_FILE:-}" ]]; then
        [[ -f "$IM4M_FILE" ]] || die "IM4M_FILE is not a file: $IM4M_FILE"
        IM4M_DEFAULT=0
        IM4M_SOURCE="operator file: $IM4M_FILE"
        IM4M_ARGS=(--im4m "$IM4M_FILE")
        return 0
    fi
    local local_im4m
    if ! local_im4m="$(python3 - <<'PY'
import json, sys
from pathlib import Path
data = json.loads(Path("manifests/blobs.json").read_text(encoding="utf-8"))
blobs = data.get("blobs")
if not isinstance(blobs, list):
    sys.exit("manifests/blobs.json has no blobs list")
paths = [e.get("path") for e in blobs if isinstance(e, dict) and e.get("role") == "im4m"]
if len(paths) > 1:
    sys.exit("manifests/blobs.json lists more than one im4m blob; keep one or set IM4M_FILE")
if len(paths) == 1:
    path = paths[0]
    if not isinstance(path, str) or not path:
        sys.exit("the im4m blob entry has no path")
    print(path)
PY
)"; then
        die "cannot select the local im4m blob from manifests/blobs.json"
    fi
    if [[ -n "$local_im4m" ]]; then
        local path="$ROOT/external/blobs/$local_im4m"
        [[ -f "$path" ]] || die "IM4M listed in manifests/blobs.json is missing: external/blobs/$local_im4m"
        IM4M_DEFAULT=0
        IM4M_SOURCE="local blob: $local_im4m"
        IM4M_ARGS=(--im4m "$path")
    fi
}

check_recipe() {
    local info
    info="$("$ORCHARD_BIN" --data "$DATA" --cache "$CACHE" fw info "$BOARD" 2>&1)" \
        || die "orchard fw info $BOARD failed"
    printf '%s\n' "$info" | grep -Fq "$IPSW_EXPECT" \
        || die "orchard data for $BOARD is not on the pinned $IPSW_EXPECT recipe"
}

build_payload() {
    mkdir -p "$WORK" "$CACHE"
    rm -rf "$FW_BUILD"
    mkdir -p "$FW_BUILD"
    say "building $BOARD $CHAIN boot set from Apple's $IPSW_EXPECT files"
    "$ORCHARD_BIN" --data "$DATA" --cache "$CACHE" fw build "$BOARD" --chain "$CHAIN" --out "$FW_BUILD" \
        ${IM4M_ARGS[@]+"${IM4M_ARGS[@]}"}
    local f
    for f in "${PAYLOAD_FILES[@]}"; do
        [[ -s "$FW_BUILD/$f" ]] || die "expected output missing from fw build: $f"
    done
    rm -rf "$PAYLOAD"
    mkdir -p "$PAYLOAD"
    cp "$FW_BUILD/"* "$PAYLOAD/"
    python3 scripts/hash_tree.py "$PAYLOAD" --output "$SUMS" >/dev/null
    python3 scripts/hash_tree.py "$PAYLOAD" --compare "$SUMS" >/dev/null \
        || die "payload hash check failed"
    {
        echo "M2 loader payload"
        echo "built (UTC): $(date -u +%Y-%m-%dT%H:%M:%SZ)"
        echo "board: $BOARD"
        echo "chain: $CHAIN"
        echo "ipsw: $IPSW_EXPECT"
        echo "orchard CLI: $ORCHARD_TOOLS_VERSION $ORCHARD_TOOLS_COMMIT ($ASSET sha256 $ASSET_SHA)"
        echo "orchard data: $ORCHARD_DATA_COMMIT"
        echo "im4m: $IM4M_SOURCE"
        echo "m1n1 Mach-O (--boot, not in payload): $M1N1_ASSET $ORCHARD_BUILD_TAG sha256 $M1N1_SHA256 bytes $M1N1_BYTES"
        echo "files:"
        sed 's/^/  /' "$SUMS"
    } > "$BUILD_INFO"
}

check_state() {
    platform
    echo "host: $(uname -s) $(uname -m) -> $ASSET"
    if [[ -f "$ORCHARD_BIN" ]]; then
        local h; h="$(sha256_of "$ORCHARD_BIN")"
        if [[ "$h" == "$ASSET_SHA" ]]; then echo "orchard CLI: ok ($("$ORCHARD_BIN" --version 2>&1 | head -n 1))"; else echo "orchard CLI: sha256 mismatch"; fi
    else
        echo "orchard CLI: not fetched yet ($ORCHARD_BIN)"
    fi
    if [[ -d "$DATA/.git" ]]; then
        echo "orchard data: $(git -C "$DATA" rev-parse HEAD 2>/dev/null || echo unreadable)"
    else
        echo "orchard data: not fetched yet ($DATA)"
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
    if [[ -f "$SUMS" && -d "$PAYLOAD" ]]; then
        if python3 scripts/hash_tree.py "$PAYLOAD" --compare "$SUMS" >/dev/null 2>&1; then
            echo "payload: ok ($PAYLOAD)"
        else
            echo "payload: does not match out/loader/SHA256SUMS"
        fi
    else
        echo "payload: not built yet ($PAYLOAD)"
    fi
}

boot_device() {
    [[ -f "$M1N1_MACHO" ]] || die "pinned m1n1 Mach-O is missing: $M1N1_MACHO"
    say "m1n1: local pinned Mach-O $M1N1_ASSET ($ORCHARD_BUILD_TAG, sha256 $M1N1_SHA256)"
    say "note: orchard run still looks up its newest dev build for the published m1n1-idevice.macho; with --m1n1 given, the bytes sent are this pinned file"
    if [[ "$IM4M_DEFAULT" -eq 0 ]]; then
        say "note: the run signs the ibss boot with orchard's pinned chip manifest, not with $IM4M_SOURCE; that override applies to out/loader/payload only"
    fi
    say "M2 handoff: waiting for the N104 in pwned DFU mode (usbliter8 board)"
    say "if no device appears, check DFU steps, RP2350 board, and the short Lightning-to-USB-A cable"
    set +e
    ORCHARD_PWNED_DFU_SECONDS="${ORCHARD_PWNED_DFU_SECONDS:-600}" \
        "$ORCHARD_BIN" --data "$DATA" --cache "$CACHE" run --boot ibss --bare --device "$BOARD" --m1n1 "$M1N1_MACHO"
    local rc=$?
    set -e
    if [[ "$rc" -ne 0 ]]; then
        echo "ERROR: orchard run exited $rc (10 = unsupported/USB, 3 = no device, 5 = device not in pwned DFU in time)" >&2
        echo "Run logs: ${XDG_CACHE_HOME:-$HOME/.cache}/orchard/logs/ (and $CACHE/logs/ if present)" >&2
        exit "$rc"
    fi
    say "m1n1 started. Capture the console output, then power-cycle and confirm stock iOS boots."
}

MODE="prepare"
for arg in "$@"; do
    case "$arg" in
        --prepare) MODE="prepare" ;;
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

platform
ensure_orchard
ensure_data
ensure_m1n1
im4m_args
check_recipe
build_payload

say "payload ready: $PAYLOAD"
say "hashes: $SUMS"
say "build info: $BUILD_INFO"
cat "$SUMS"

if [[ "$MODE" == "boot" ]]; then
    boot_device
else
    echo
    say "m1n1 for --boot: $M1N1_MACHO"
    echo "Device day:"
    echo "  1. Flash the RP2350 board with the matching UF2 from external/usbliter8/rp2350/ (loader/entry-tool.md)."
    echo "  2. Read lab/m2-runbook.md and check the stop rules."
    echo "  3. With the N104 in DFU and the board attached, run:"
    echo "       build-drivers/loader.sh --boot"
fi
