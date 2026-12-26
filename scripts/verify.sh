#!/usr/bin/env bash
# Static checks for the plan scaffold. No device or network access is needed.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 2

rc=0
run() {
    echo "== $* =="
    "$@" || rc=1
}

run python3 scripts/verify_repo.py
run python3 scripts/verify_blobs.py
run python3 scripts/verify_blobs.py --self-test
run python3 scripts/verify_pins.py --require
run python3 scripts/verify_boot_pins.py
run python3 scripts/hash_tree.py --self-test
run python3 scripts/mk_initramfs.py --self-test
run bash -n build-drivers/boot-pins.sh
run bash -n build-drivers/loader.sh
run bash -n build-drivers/kernel.sh
run bash -n scripts/build.sh
run bash -n scripts/host-doctor.sh
run bash -n scripts/verify.sh
run build-drivers/loader.sh --check
run build-drivers/kernel.sh --check

echo
if [[ "$rc" -eq 0 ]]; then
    echo "PASS: static verification passed"
else
    echo "FAIL: one or more static checks failed"
fi
exit "$rc"
