#!/usr/bin/env python3
"""Check the shared Orchard boot pins used by the M2 and M3A drivers.

build-drivers/boot-pins.sh is the single source of the Orchard CLI, Orchard
data, and m1n1 Mach-O pins. build-drivers/loader.sh and
build-drivers/kernel.sh must source it and must not define a shared pin
themselves. This script also checks the values against
manifests/upstreams.json, and checks the M3-only pins in
build-drivers/kernel.sh (Linux commit, defconfig, DTB, tool-components,
BusyBox, toolchain tag) against the same manifest.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_PINS = ROOT / "build-drivers/boot-pins.sh"
DEFAULT_MANIFEST = ROOT / "manifests/upstreams.json"
DRIVERS = ("build-drivers/loader.sh", "build-drivers/kernel.sh")
M3_PINS = {
    "LINUX_URL",
    "LINUX_COMMIT",
    "LINUX_VERSION",
    "DEFCONFIG",
    "DEFCONFIG_SHA256",
    "DTB_NAME",
    "DTB_TOKEN",
    "TOOL_COMPONENTS_URL",
    "TOOL_COMPONENTS_SHA256",
    "BUSYBOX_SHA256",
    "BUSYBOX_BYTES",
    "TOOLCHAIN_TAG",
}
SOURCE_LINE = 'source "$ROOT/build-drivers/boot-pins.sh"'
REQUIRED_PINS = {
    "ORCHARD_TOOLS_VERSION",
    "ORCHARD_TOOLS_COMMIT",
    "ORCHARD_TOOLS_VERSION_TEXT",
    "ORCHARD_DATA_URL",
    "ORCHARD_DATA_COMMIT",
    "ORCHARD_BUILD_TAG",
    "M1N1_SOURCE_COMMIT",
    "M1N1_ASSET",
    "M1N1_URL",
    "M1N1_SHA256",
    "M1N1_BYTES",
    "SHA_LINUX_X86_64",
    "SHA_LINUX_AARCH64",
    "SHA_MACOS",
}
ASSIGN = re.compile(r'^\s*([A-Z][A-Z0-9_]*)=(?:"([^"]*)"|([^\s#]+))')
HEX40 = re.compile(r"^[0-9a-f]{40}$")
HEX64 = re.compile(r"^[0-9a-f]{64}$")


def parse_pins(text: str) -> tuple[dict[str, str], list[str]]:
    values: dict[str, str] = {}
    errors: list[str] = []
    for number, line in enumerate(text.splitlines(), 1):
        match = ASSIGN.match(line)
        if not match:
            continue
        key = match.group(1)
        value = match.group(2) if match.group(2) is not None else match.group(3)
        if key in values:
            errors.append(f"pin {key} is defined twice (line {number})")
            continue
        values[key] = value
    return values, errors


def check_values(values: dict[str, str], errors: list[str]) -> None:
    for key in sorted(REQUIRED_PINS):
        if not values.get(key):
            errors.append(f"missing pin {key}")
    for key in ("ORCHARD_TOOLS_COMMIT", "ORCHARD_DATA_COMMIT", "M1N1_SOURCE_COMMIT"):
        if key in values and not HEX40.fullmatch(values[key]):
            errors.append(f"{key} is not a 40-character commit hash")
    for key in ("M1N1_SHA256", "SHA_LINUX_X86_64", "SHA_LINUX_AARCH64", "SHA_MACOS"):
        if key in values and not HEX64.fullmatch(values[key]):
            errors.append(f"{key} is not a 64-character SHA-256")
    if "M1N1_BYTES" in values and not values["M1N1_BYTES"].isdigit():
        errors.append("M1N1_BYTES is not a number")
    if all(key in values for key in ("ORCHARD_BUILD_TAG", "M1N1_ASSET", "M1N1_URL")):
        expected = (
            "https://github.com/OrchardLinux/orchard/releases/download/"
            f"{values['ORCHARD_BUILD_TAG']}/{values['M1N1_ASSET']}"
        )
        got = values["M1N1_URL"]
        for variable in ("ORCHARD_BUILD_TAG", "M1N1_ASSET"):
            got = got.replace(f"${variable}", values[variable])
        if got != expected:
            errors.append(f"M1N1_URL is {got!r}, expected {expected!r}")


def check_manifest(values: dict[str, str], data: object, errors: list[str]) -> None:
    upstreams = data.get("upstreams") if isinstance(data, dict) else None
    if not isinstance(upstreams, list):
        errors.append("manifest has no upstreams list")
        return
    by_id = {entry.get("id"): entry for entry in upstreams if isinstance(entry, dict)}

    tools = by_id.get("orchardlinux-tools")
    if not isinstance(tools, dict):
        errors.append("manifest is missing orchardlinux-tools")
    else:
        if tools.get("revision") != values.get("ORCHARD_TOOLS_COMMIT"):
            errors.append("orchardlinux-tools revision does not match ORCHARD_TOOLS_COMMIT")
        version = str(tools.get("version", ""))
        for key in ("ORCHARD_TOOLS_VERSION", "ORCHARD_TOOLS_VERSION_TEXT"):
            if values.get(key) and values[key] not in version:
                errors.append(f"orchardlinux-tools version lacks {key} {values[key]!r}")
        notes = str(tools.get("notes", ""))
        for key in ("SHA_LINUX_X86_64", "SHA_LINUX_AARCH64", "SHA_MACOS"):
            if values.get(key) and values[key] not in notes:
                errors.append(f"orchardlinux-tools notes lack {key} {values[key]}")

    orchard = by_id.get("orchardlinux-orchard")
    if not isinstance(orchard, dict):
        errors.append("manifest is missing orchardlinux-orchard")
    else:
        if orchard.get("revision") != values.get("ORCHARD_DATA_COMMIT"):
            errors.append("orchardlinux-orchard revision does not match ORCHARD_DATA_COMMIT")
        url = str(orchard.get("url", ""))
        data_url = values.get("ORCHARD_DATA_URL", "")
        if data_url not in (url, f"{url}.git"):
            errors.append("orchardlinux-orchard url does not match ORCHARD_DATA_URL")
        text = f"{orchard.get('version', '')} {orchard.get('notes', '')}"
        for key in ("ORCHARD_BUILD_TAG", "M1N1_ASSET", "M1N1_SHA256", "M1N1_BYTES"):
            if values.get(key) and values[key] not in text:
                errors.append(f"orchardlinux-orchard entry lacks {key} {values[key]}")

    m1n1 = by_id.get("orchardlinux-m1n1")
    if not isinstance(m1n1, dict):
        errors.append("manifest is missing orchardlinux-m1n1")
    elif m1n1.get("revision") != values.get("M1N1_SOURCE_COMMIT"):
        errors.append("orchardlinux-m1n1 revision does not match M1N1_SOURCE_COMMIT")


def check_m3_values(values: dict[str, str], errors: list[str]) -> None:
    for key in sorted(M3_PINS):
        if not values.get(key):
            errors.append(f"build-drivers/kernel.sh: missing pin {key}")
    if "LINUX_COMMIT" in values and not HEX40.fullmatch(values["LINUX_COMMIT"]):
        errors.append("build-drivers/kernel.sh: LINUX_COMMIT is not a 40-character commit hash")
    for key in ("DEFCONFIG_SHA256", "TOOL_COMPONENTS_SHA256", "BUSYBOX_SHA256"):
        if key in values and not HEX64.fullmatch(values[key]):
            errors.append(f"{key} is not a 64-character SHA-256")
    if "BUSYBOX_BYTES" in values and not values["BUSYBOX_BYTES"].isdigit():
        errors.append("BUSYBOX_BYTES is not a number")
    if all(key in values for key in ("ORCHARD_BUILD_TAG", "TOOL_COMPONENTS_URL")):
        expected = (
            "https://github.com/OrchardLinux/orchard/releases/download/"
            f"{values['ORCHARD_BUILD_TAG']}/tool-components.tar.gz"
        )
        got = values["TOOL_COMPONENTS_URL"].replace(
            "$ORCHARD_BUILD_TAG", values["ORCHARD_BUILD_TAG"]
        )
        if got != expected:
            errors.append(f"TOOL_COMPONENTS_URL is {got!r}, expected {expected!r}")


def check_m3_manifest(values: dict[str, str], data: object, errors: list[str]) -> None:
    upstreams = data.get("upstreams") if isinstance(data, dict) else None
    if not isinstance(upstreams, list):
        return
    by_id = {entry.get("id"): entry for entry in upstreams if isinstance(entry, dict)}

    linux = by_id.get("orchardlinux-linux")
    if not isinstance(linux, dict):
        errors.append("manifest is missing orchardlinux-linux")
    else:
        if linux.get("revision") != values.get("LINUX_COMMIT"):
            errors.append("orchardlinux-linux revision does not match LINUX_COMMIT")
        url = str(linux.get("url", ""))
        linux_url = values.get("LINUX_URL", "")
        if linux_url not in (url, f"{url}.git"):
            errors.append("orchardlinux-linux url does not match LINUX_URL")
        if values.get("LINUX_VERSION") and values["LINUX_VERSION"] not in str(
            linux.get("version", "")
        ):
            errors.append(
                f"orchardlinux-linux version lacks LINUX_VERSION {values['LINUX_VERSION']!r}"
            )
        notes = str(linux.get("notes", ""))
        for key in ("DEFCONFIG", "DEFCONFIG_SHA256", "DTB_NAME", "DTB_TOKEN"):
            if values.get(key) and values[key] not in notes:
                errors.append(f"orchardlinux-linux notes lack {key} {values[key]}")

    orchard = by_id.get("orchardlinux-orchard")
    if not isinstance(orchard, dict):
        errors.append("manifest is missing orchardlinux-orchard")
    else:
        text = f"{orchard.get('version', '')} {orchard.get('notes', '')}"
        for key in (
            "TOOL_COMPONENTS_SHA256",
            "BUSYBOX_SHA256",
            "BUSYBOX_BYTES",
            "TOOLCHAIN_TAG",
        ):
            if values.get(key) and values[key] not in text:
                errors.append(f"orchardlinux-orchard entry lacks {key} {values[key]}")


def check_m3_pins(manifest: object) -> list[str]:
    errors: list[str] = []
    path = ROOT / "build-drivers/kernel.sh"
    if not path.is_file():
        return ["build-drivers/kernel.sh: missing"]
    pins_path = ROOT / "build-drivers/boot-pins.sh"
    shared_values: dict[str, str] = {}
    if pins_path.is_file():
        shared_values, _ = parse_pins(pins_path.read_text(encoding="utf-8"))
    kernel_values, parse_errors = parse_pins(path.read_text(encoding="utf-8"))
    for error in parse_errors:
        if "defined twice" not in error:
            errors.append(f"build-drivers/kernel.sh: {error}")
    values = {**shared_values, **kernel_values}
    check_m3_values(values, errors)
    check_m3_manifest(kernel_values, manifest, errors)
    return errors


def check_drivers(pins_text: str) -> list[str]:
    errors: list[str] = []
    keys = set(parse_pins(pins_text)[0])
    for rel in DRIVERS:
        path = ROOT / rel
        if not path.is_file():
            errors.append(f"{rel}: missing")
            continue
        lines = path.read_text(encoding="utf-8").splitlines()
        source_index = None
        for index, line in enumerate(lines):
            if line.strip() == SOURCE_LINE:
                source_index = index
                break
        if source_index is None:
            errors.append(f"{rel}: does not source build-drivers/boot-pins.sh")
            continue
        for number, line in enumerate(lines, 1):
            match = ASSIGN.match(line)
            if match and match.group(1) in keys:
                errors.append(
                    f"{rel}:{number}: defines shared pin {match.group(1)}; "
                    "edit build-drivers/boot-pins.sh instead"
                )
        header = "\n".join(lines[:source_index])
        for key in sorted(keys):
            if re.search(rf"\$\{{?{key}\b", header):
                errors.append(f"{rel}: uses ${key} before sourcing build-drivers/boot-pins.sh")
    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pins", default=str(DEFAULT_PINS), help="shared pin file to check")
    parser.add_argument("--manifest", default=str(DEFAULT_MANIFEST), help="upstream manifest to check")
    args = parser.parse_args()

    pins_path = Path(args.pins)
    manifest_path = Path(args.manifest)
    try:
        pins_text = pins_path.read_text(encoding="utf-8")
    except OSError as exc:
        print(f"ERROR: cannot read {pins_path}: {exc}", file=sys.stderr)
        return 2
    try:
        data = json.loads(manifest_path.read_text(encoding="utf-8"))
    except OSError as exc:
        print(f"ERROR: cannot read {manifest_path}: {exc}", file=sys.stderr)
        return 2
    except json.JSONDecodeError as exc:
        print(f"ERROR: invalid JSON in {manifest_path}: {exc}", file=sys.stderr)
        return 2

    errors: list[str] = []
    values, parse_errors = parse_pins(pins_text)
    errors.extend(parse_errors)
    check_values(values, errors)
    check_manifest(values, data, errors)
    errors.extend(check_drivers(pins_text))
    errors.extend(check_m3_pins(data))

    for error in errors:
        print(f"ERROR: {error}")
    if errors:
        print(f"FAIL: {len(errors)} shared boot pin error(s)")
        return 1
    print(
        "OK: shared boot pins and M3-only kernel pins match "
        "manifests/upstreams.json; loader.sh and kernel.sh source "
        "build-drivers/boot-pins.sh"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
