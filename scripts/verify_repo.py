#!/usr/bin/env python3
"""Static checks for the A13 research plan scaffold."""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

REQUIRED_PATHS = [
    "README.md",
    ".gitignore",
    "docs/00-scope.md",
    "docs/01-architecture-and-boundaries.md",
    "docs/02-precedents.md",
    "docs/03-milestones.md",
    "docs/04-repo-layout.md",
    "docs/05-reproducibility.md",
    "docs/06-open-questions-and-lab.md",
    "docs/handoff.md",
    "docs/08-research-report.md",
    "docs/references.md",
    "loader/README.md",
    "loader/chain-of-trust.md",
    "kernel/README.md",
    "kernel/configs/.gitkeep",
    "kernel/patches/.gitkeep",
    "device-trees/README.md",
    "device-trees/n104/README.md",
    "hal-stubs/README.md",
    "hal-stubs/manifest.json",
    "scripts/build.sh",
    "scripts/host-doctor.sh",
    "scripts/verify.sh",
    "scripts/verify_repo.py",
    "scripts/verify_blobs.py",
    "scripts/verify_pins.py",
    "scripts/verify_boot_pins.py",
    "scripts/hash_tree.py",
    "build-drivers/boot-pins.sh",
    "manifests/README.md",
    "manifests/blobs.json",
    "manifests/upstreams.json",
    "lab/README.md",
    "lab/evidence-template.md",
    "lab/m1-record-template.md",
    "external/README.md",
    "external/blobs/.gitkeep",
]

DOC_MARKERS = {
    "docs/01-architecture-and-boundaries.md": [
        "UNVERIFIED",
        "BootROM",
        "iBoot",
        "SEP",
        "PAC",
        "Display",
        "DCP",
        "USB",
        "PCIe",
        "Baseband",
        "Wi-Fi",
        "Audio",
        "Power",
        "Storage",
    ],
    "docs/03-milestones.md": [
        "M0",
        "M1",
        "M2",
        "M3A",
        "M3B",
        "M4A",
        "M4B",
        "Exit criteria",
        "Failure modes",
    ],
    "docs/06-open-questions-and-lab.md": ["OQ-01", "OQ-20", "UNVERIFIED"],
}

FORBIDDEN_SUFFIXES = {
    ".ipsw",
    ".im4p",
    ".img4",
    ".im4m",
    ".shsh",
    ".shsh2",
    ".dmg",
    ".uf2",
}
FORBIDDEN_NAMES = {"exploit.c", "exploit.h", "checkm8.py"}
SKIP_TOP = {"external", ".git", "out", "logs", "__pycache__"}
MAX_FILE_BYTES = 1024 * 1024


def fail(errors: list[str], message: str) -> None:
    errors.append(message)


def check_hal_manifest(errors: list[str]) -> None:
    path = ROOT / "hal-stubs/manifest.json"
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        fail(errors, f"hal-stubs/manifest.json cannot be parsed: {exc}")
        return

    if data.get("schema") != 1:
        fail(errors, "hal-stubs/manifest.json: schema must be 1")
    if data.get("target") != "n104":
        fail(errors, "hal-stubs/manifest.json: target must be n104")

    policy = data.get("policy", {})
    if policy.get("default") != "FAIL_CLOSED":
        fail(errors, "hal-stubs/manifest.json: policy.default must be FAIL_CLOSED")
    if policy.get("fake_success") is not False:
        fail(errors, "hal-stubs/manifest.json: policy.fake_success must be false")
    for key in ("sep_access", "modem_access", "persistent_storage"):
        if policy.get(key) is not False:
            fail(errors, f"hal-stubs/manifest.json: policy.{key} must be false")

    paths = data.get("required_software_paths")
    if not isinstance(paths, list) or not paths:
        fail(errors, "hal-stubs/manifest.json: required_software_paths must be a non-empty list")

    stubs = data.get("stubs")
    if not isinstance(stubs, list) or not stubs:
        fail(errors, "hal-stubs/manifest.json: stubs must be a non-empty list")
        return

    seen = set()
    for index, stub in enumerate(stubs):
        if not isinstance(stub, dict):
            fail(errors, f"hal-stubs/manifest.json: stubs[{index}] is not an object")
            continue
        stub_id = stub.get("id")
        if not stub_id:
            fail(errors, f"hal-stubs/manifest.json: stubs[{index}] has no id")
        elif stub_id in seen:
            fail(errors, f"hal-stubs/manifest.json: duplicate stub id {stub_id}")
        else:
            seen.add(stub_id)
        behavior = str(stub.get("behavior", ""))
        if "UNSUPPORTED" not in behavior.upper():
            fail(errors, f"hal-stubs/manifest.json: stub {stub_id} must return UNSUPPORTED")
        if "fake success" in behavior.lower() and "no fake" not in behavior.lower():
            fail(errors, f"hal-stubs/manifest.json: stub {stub_id} allows fake success")

    required_stubs = {"internal-audio", "camera", "cellular", "biometrics", "native-gpu"}
    missing = sorted(required_stubs - seen)
    if missing:
        fail(errors, f"hal-stubs/manifest.json: missing required stubs: {', '.join(missing)}")


def check_docs(errors: list[str]) -> None:
    for rel, markers in DOC_MARKERS.items():
        path = ROOT / rel
        try:
            text = path.read_text(encoding="utf-8")
        except OSError as exc:
            fail(errors, f"{rel}: cannot read: {exc}")
            continue
        for marker in markers:
            if marker not in text:
                fail(errors, f"{rel}: missing required marker {marker!r}")


def check_tree(errors: list[str], warnings: list[str]) -> None:
    for path in sorted(ROOT.rglob("*")):
        rel = path.relative_to(ROOT)
        if rel.parts and rel.parts[0] in SKIP_TOP:
            continue
        if path.is_symlink():
            warnings.append(f"symlink in repository: {rel.as_posix()}")
            continue
        if not path.is_file():
            continue
        if path.suffix.lower() in FORBIDDEN_SUFFIXES:
            fail(errors, f"forbidden binary/firmware file in repository: {rel.as_posix()}")
        if path.name.lower() in FORBIDDEN_NAMES:
            fail(errors, f"forbidden exploit source file in repository: {rel.as_posix()}")
        size = path.stat().st_size
        if size > MAX_FILE_BYTES:
            fail(errors, f"file larger than 1 MiB outside external/out/logs: {rel.as_posix()} ({size} bytes)")

    external_blobs = ROOT / "external/blobs"
    if external_blobs.is_dir():
        files = [p.name for p in external_blobs.iterdir() if p.is_file() and p.name != ".gitkeep"]
        if files:
            warnings.append(
                "external/blobs has local files; verify_blobs.py checks them against the manifest"
            )


def main() -> int:
    errors: list[str] = []
    warnings: list[str] = []

    for rel in REQUIRED_PATHS:
        if not (ROOT / rel).exists():
            fail(errors, f"required path is missing: {rel}")

    for rel in ("manifests/blobs.json", "manifests/upstreams.json"):
        path = ROOT / rel
        if path.exists():
            try:
                json.loads(path.read_text(encoding="utf-8"))
            except json.JSONDecodeError as exc:
                fail(errors, f"{rel}: invalid JSON: {exc}")

    if (ROOT / "hal-stubs/manifest.json").exists():
        check_hal_manifest(errors)

    check_docs(errors)
    check_tree(errors, warnings)

    for warning in warnings:
        print(f"WARN: {warning}")
    for error in errors:
        print(f"ERROR: {error}")

    if errors:
        print(f"FAIL: {len(errors)} repository check error(s)")
        return 1
    print("OK: repository structure, labels, and HAL policy checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
