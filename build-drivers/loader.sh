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
              Needs network for the pinned fetches (Orchard CLI release,
              Orchard data commit, Apple 18.6.2 / 22G100 byte ranges).
              Does not touch any device.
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
    chmod +x scripts/verify.sh 2>/dev/null || true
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

im4m_args() {
    IM4M_ARGS=()
    if [[ -n "${IM4M_FILE:-}" ]]; then
        [[ -f "$IM4M_FILE" ]] || die "IM4M_FILE is not a file: $IM4M_FILE"
        IM4M_SOURCE="operator file: $IM4M_FILE"
        IM4M_ARGS=(--im4m "$IM4M_FILE")
        return 0
    fi
    local local_im4m
    local_im4m="$(python3 - <<'PY'
import json
from pathlib import Path
p = Path("manifests/blobs.json")
try:
    data = json.loads(p.read_text(encoding="utf-8"))
except Exception:
    raise SystemExit(0)
for entry in data.get("blobs", []):
    if isinstance(entry, dict) and entry.get("role") == "im4m":
        print(entry.get("path", ""))
        break
PY
)"
    if [[ -n "$local_im4m" ]]; then
        local path="$ROOT/external/blobs/$local_im4m"
        [[ -f "$path" ]] || die "IM4M listed in manifests/blobs.json is missing: external/blobs/$local_im4m"
        IM4M_SOURCE="local blob: $local_im4m"
        IM4M_ARGS=(--im4m "$path")
    else
        IM4M_SOURCE="orchard bundled chip manifest (pin checked by orchard)"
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
    say "M2 handoff: waiting for the N104 in pwned DFU mode (usbliter8 board)"
    say "if no device appears, check DFU steps, RP2350 board, and the short Lightning-to-USB-A cable"
    set +e
    ORCHARD_PWNED_DFU_SECONDS="${ORCHARD_PWNED_DFU_SECONDS:-600}" \
        "$ORCHARD_BIN" --data "$DATA" --cache "$CACHE" run --boot ibss --bare --device "$BOARD"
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
    echo "Device day:"
    echo "  1. Flash the RP2350 board with the matching UF2 from external/usbliter8/rp2350/ (loader/entry-tool.md)."
    echo "  2. Read lab/m2-runbook.md and check the stop rules."
    echo "  3. With the N104 in DFU and the board attached, run:"
    echo "       build-drivers/loader.sh --boot"
fi
