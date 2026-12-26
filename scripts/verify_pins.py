#!/usr/bin/env python3
"""Validate upstream pins in manifests/upstreams.json.

Without --require, unpinned entries are warnings. With --require, they are
errors and the build gate stays closed.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HEX40 = re.compile(r"^[0-9a-f]{40}$")
HEX64 = re.compile(r"^[0-9a-f]{64}$")
REQUIRED_FIELDS = ("id", "kind", "url", "revision", "version", "license", "role", "status")
REQUIRED_IDS = {
    "orchardlinux-orchard",
    "orchardlinux-linux",
    "orchardlinux-m1n1",
    "project-cascadia",
    "hoolock-linux-t8030",
    "usbliter8-mirror",
    "aosp-gsi",
}
LICENSE_PLACEHOLDERS = {"", "unknown", "tbd", "none", "n/a"}


def validate(data: object, require_pins: bool) -> tuple[list[str], list[str], dict[str, int]]:
    errors: list[str] = []
    warnings: list[str] = []
    stats = {"total": 0, "pinned": 0, "unpinned": 0}

    if not isinstance(data, dict):
        return ["manifest root must be a JSON object"], warnings, stats
    if data.get("schema") != 1:
        errors.append("manifest schema must be 1")

    upstreams = data.get("upstreams")
    if not isinstance(upstreams, list):
        return errors + ["manifest upstreams must be a list"], warnings, stats

    seen: set[str] = set()
    for index, entry in enumerate(upstreams):
        prefix = f"upstreams[{index}]"
        if not isinstance(entry, dict):
            errors.append(f"{prefix}: entry must be an object")
            continue
        for field in REQUIRED_FIELDS:
            if field not in entry:
                errors.append(f"{prefix}: missing field {field}")

        upstream_id = entry.get("id")
        if not isinstance(upstream_id, str) or not upstream_id:
            errors.append(f"{prefix}: id must be a non-empty string")
            upstream_id = f"#{index}"
        elif upstream_id in seen:
            errors.append(f"{prefix}: duplicate id {upstream_id!r}")
        else:
            seen.add(upstream_id)

        stats["total"] += 1
        kind = entry.get("kind")
        if kind not in {"git", "archive"}:
            errors.append(f"{prefix} ({upstream_id}): kind must be git or archive")

        url = entry.get("url")
        if not isinstance(url, str) or not url.startswith("https://"):
            errors.append(f"{prefix} ({upstream_id}): url must start with https://")

        role = entry.get("role")
        if not isinstance(role, str) or not role.strip():
            errors.append(f"{prefix} ({upstream_id}): role must be non-empty")

        status = entry.get("status")
        if status not in {"pinned", "unpinned"}:
            errors.append(f"{prefix} ({upstream_id}): status must be pinned or unpinned")
            continue

        revision = entry.get("revision")
        license_value = entry.get("license")
        license_text = license_value.strip().lower() if isinstance(license_value, str) else ""

        if status == "pinned":
            stats["pinned"] += 1
            if kind == "git" and not (isinstance(revision, str) and HEX40.fullmatch(revision)):
                errors.append(
                    f"{prefix} ({upstream_id}): pinned git entry needs a 40-character commit hash"
                )
            if kind == "archive" and not (isinstance(revision, str) and HEX64.fullmatch(revision)):
                errors.append(
                    f"{prefix} ({upstream_id}): pinned archive entry needs a 64-character SHA-256"
                )
            if not isinstance(entry.get("version"), str) or not entry["version"].strip():
                errors.append(f"{prefix} ({upstream_id}): pinned entry needs a version string")
            if license_text in LICENSE_PLACEHOLDERS:
                errors.append(f"{prefix} ({upstream_id}): pinned entry needs a real license")
        else:
            stats["unpinned"] += 1
            if revision not in (None, ""):
                errors.append(
                    f"{prefix} ({upstream_id}): unpinned entry must have revision null"
                )
            if license_text in LICENSE_PLACEHOLDERS:
                warnings.append(f"{upstream_id}: unpinned and license not cleared")
            warnings.append(f"{upstream_id}: unpinned")
            if require_pins:
                errors.append(f"{prefix} ({upstream_id}): unpinned entry blocks the build gate")

    missing_ids = sorted(REQUIRED_IDS - seen)
    for missing in missing_ids:
        errors.append(f"required upstream entry is missing: {missing}")

    return errors, warnings, stats


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--manifest",
        default=str(ROOT / "manifests/upstreams.json"),
        help="path to upstream manifests (default: manifests/upstreams.json)",
    )
    parser.add_argument(
        "--require",
        action="store_true",
        help="treat unpinned entries as errors (build gate mode)",
    )
    args = parser.parse_args()

    path = Path(args.manifest)
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except OSError as exc:
        print(f"ERROR: cannot read {path}: {exc}", file=sys.stderr)
        return 2
    except json.JSONDecodeError as exc:
        print(f"ERROR: invalid JSON in {path}: {exc}", file=sys.stderr)
        return 2

    errors, warnings, stats = validate(data, args.require)
    for warning in warnings:
        print(f"WARN: {warning}")
    for error in errors:
        print(f"ERROR: {error}")

    if errors:
        print(f"FAIL: {len(errors)} pin check error(s)")
        return 1
    print(
        f"OK: {stats['total']} upstream entries checked "
        f"({stats['pinned']} pinned, {stats['unpinned']} unpinned)"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
