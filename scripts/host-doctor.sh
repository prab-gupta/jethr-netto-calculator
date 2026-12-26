#!/usr/bin/env bash
# Report host readiness. This script does not install anything and does not touch a device.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

missing_core=0
echo "== host =="
uname -srm
echo "logical CPUs: $(getconf _NPROCESSORS_ONLN 2>/dev/null || echo unknown)"
echo "memory: $(awk '/MemTotal/ {printf "%.1f GiB", $2/1048576}' /proc/meminfo 2>/dev/null || echo unknown)"

avail_kb="$(df -Pk "$ROOT" 2>/dev/null | awk 'NR==2 {print $4}')"
if [[ "$avail_kb" =~ ^[0-9]+$ ]]; then
    echo "disk free at repo: $(awk -v kb="$avail_kb" 'BEGIN {printf "%.1f GiB", kb/1048576}')"
    if (( avail_kb < 300 * 1024 * 1024 )); then
        echo "NOTE: AOSP builds need much more free disk than this planning workspace; see docs/06-open-questions-and-lab.md."
    fi
else
    echo "disk free at repo: unknown"
fi

echo
echo "== core required tools =="
for tool in python3 git bash; do
    if command -v "$tool" >/dev/null 2>&1; then
        printf "%-12s %-8s %s\n" "$tool" "found" "$(command -v "$tool")"
    else
        printf "%-12s %-8s %s\n" "$tool" "MISSING" "install it before running checks"
        missing_core=1
    fi
done

if command -v python3 >/dev/null 2>&1; then
    if python3 -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 9) else 1)' >/dev/null 2>&1; then
        echo "python3 version: $(python3 --version 2>&1)"
    else
        echo "ERROR: Python 3.9 or newer is required"
        missing_core=1
    fi
fi

echo
echo "== optional milestone tools =="
show_optional() {
    local name="$1"
    shift
    local detail
    if command -v "$name" >/dev/null 2>&1; then
        if [[ "$#" -gt 0 ]]; then
            detail="$("$@" 2>&1 | sed -n '1p')"
            [[ -n "$detail" ]] || detail="version output unavailable"
        else
            detail="$(command -v "$name")"
        fi
        printf "%-12s %-8s %s\n" "$name" "found" "$detail"
    else
        printf "%-12s %-8s %s\n" "$name" "missing" "needed for the milestone listed in the plan"
    fi
}

show_optional clang clang --version
show_optional rustc rustc --version
show_optional cargo cargo --version
show_optional cmake cmake --version
show_optional ninja ninja --version
show_optional dtc dtc --version
show_optional ipsw ipsw version
show_optional irecovery
show_optional docker docker --version
show_optional podman podman --version
show_optional picotool picotool version
show_optional repo repo --version

echo
if [[ "$missing_core" -eq 0 ]]; then
    echo "OK: core host checks passed (optional tools may still be missing)"
else
    echo "FAIL: core host tools are missing or too old"
fi
exit "$missing_core"
