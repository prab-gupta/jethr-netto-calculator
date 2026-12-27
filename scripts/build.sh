#!/usr/bin/env bash
# Fail-closed build gate. It never pretends a missing stage has been built.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

usage() {
    cat <<'EOF'
Usage:
  scripts/build.sh plan
  scripts/build.sh host
  scripts/build.sh <loader|kernel|dtb|gsi|image> [--dry-run]

Stages:
  host    run the host readiness report
  loader  M2: RAM handoff payload (external entry tool + pinned iBSS + m1n1)
  kernel  M3A: 16K Linux kernel, N104 DTB, initramfs
  dtb     M3B: N104 device-tree overlay and validation build
  gsi     M4B: AOSP/GSI + vendor glue + software graphics + HAL stubs
  image   M4B: assemble the RAM payload and hash it

A real build runs scripts/verify_pins.py --require and scripts/verify_blobs.py,
then calls build-drivers/<stage>.sh. That driver is added only when the stage
exists. Until then the gate exits 2.
EOF
}

if [[ "$#" -lt 1 ]]; then
    usage >&2
    exit 64
fi

stage="$1"
shift
dry_run=0
driver_args=()
while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --dry-run) dry_run=1 ;;
        -h|--help) usage; exit 0 ;;
        *) driver_args+=("$1") ;;
    esac
    shift
done

if [[ "$stage" == "plan" ]]; then
    cat <<'EOF'
A13 iPhone 11 research build stages (all fail closed until pinned):
  host    M1  scripts/host-doctor.sh
  loader  M2  external usbliter8 -> pinned iBSS/IM4M -> m1n1 (driver: build-drivers/loader.sh)
  kernel  M3A 16K Linux kernel + N104 DTB + initramfs (driver: build-drivers/kernel.sh)
  dtb     M3B N104 overlay + bootargs (driver not yet added)
  gsi     M4B Android 16K GSI + vendor glue + SwANGLE + HAL stubs (driver not yet added)
  image   M4B RAM payload assembly + SHA256SUMS (driver not yet added)

Real builds require:
  1. python3 scripts/verify_pins.py --require  (all upstreams pinned)
  2. python3 scripts/verify_blobs.py          (local Apple inputs hashed)
  3. build-drivers/<stage>.sh                 (reviewed, pinned commands)

Use "scripts/build.sh <stage> --dry-run" to see the blockers without building.
EOF
    exit 0
fi

case "$stage" in
    host)
        exec "$ROOT/scripts/host-doctor.sh"
        ;;
    loader|kernel|dtb|gsi|image)
        ;;
    *)
        echo "ERROR: unknown stage: $stage" >&2
        usage >&2
        exit 64
        ;;
esac

python3 scripts/verify_repo.py

if [[ "$dry_run" -eq 1 ]]; then
    python3 scripts/verify_blobs.py
    python3 scripts/verify_pins.py
    echo "[dry-run] stage '$stage' would run build-drivers/$stage.sh after pins and blobs pass."
    exit 0
fi

echo "== pins required for a real build =="
if ! python3 scripts/verify_pins.py --require; then
    echo "BLOCKED: pin every upstream in manifests/upstreams.json before building." >&2
    exit 1
fi

echo "== local blobs =="
python3 scripts/verify_blobs.py

driver="$ROOT/build-drivers/$stage.sh"
if [[ ! -x "$driver" ]]; then
    echo "BLOCKED: no pinned build driver at build-drivers/$stage.sh" >&2
    echo "Add the reviewed, pinned commands for this stage after its milestone starts." >&2
    echo "Do not run an unpinned upstream command by hand and call it a project build." >&2
    exit 2
fi

exec "$driver" ${driver_args[@]+"${driver_args[@]}"}
