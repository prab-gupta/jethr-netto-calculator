#!/usr/bin/env python3
"""Verify local-only blobs against manifests/blobs.json.

The repository ships no blobs. Every file under external/blobs/ must be listed
with its SHA-256, size, source, version, license, role, and redistribution rule.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
import tempfile
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
HEX64 = re.compile(r"^[0-9a-f]{64}$")
ID_RE = re.compile(r"^[a-z0-9][a-z0-9._-]{1,63}$")
REQUIRED_FIELDS = (
    "id",
    "path",
    "sha256",
    "size_bytes",
    "source_url",
    "ipsw_product",
    "ipsw_version",
    "ipsw_build",
    "license",
    "redistribution",
    "role",
)
ALLOWED_REDISTRIBUTION = ["user-supplied-only"]


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def validate_manifest(data: object, blobs_dir: Path) -> tuple[list[str], dict[str, int]]:
    errors: list[str] = []
    stats = {"listed": 0, "matched": 0, "bytes": 0}

    if not isinstance(data, dict):
        return ["manifest root must be a JSON object"], stats
    if data.get("schema") != 1:
        errors.append("manifest schema must be 1")

    policy = data.get("policy")
    if not isinstance(policy, dict):
        errors.append("manifest policy must be an object")
    else:
        if policy.get("commit_blobs") is not False:
            errors.append("policy.commit_blobs must be false")
        if policy.get("allowed_redistribution") != ALLOWED_REDISTRIBUTION:
            errors.append(
                "policy.allowed_redistribution must be exactly ['user-supplied-only']"
            )

    blobs = data.get("blobs")
    if not isinstance(blobs, list):
        errors.append("manifest blobs must be a list")
        return errors, stats

    blobs_dir = blobs_dir.resolve()
    if not blobs_dir.is_dir():
        errors.append(f"blobs directory does not exist: {blobs_dir}")
        return errors, stats

    seen_ids: set[str] = set()
    seen_paths: set[str] = set()

    for index, entry in enumerate(blobs):
        prefix = f"blobs[{index}]"
        if not isinstance(entry, dict):
            errors.append(f"{prefix}: entry must be an object")
            continue

        before = len(errors)
        for field in REQUIRED_FIELDS:
            value = entry.get(field)
            if value is None or (isinstance(value, str) and not value.strip()):
                errors.append(f"{prefix}: missing required field {field}")

        if len(errors) > before:
            continue

        blob_id = entry["id"]
        if not isinstance(blob_id, str) or not ID_RE.fullmatch(blob_id):
            errors.append(f"{prefix}: invalid id {blob_id!r}")
        elif blob_id in seen_ids:
            errors.append(f"{prefix}: duplicate id {blob_id!r}")
        else:
            seen_ids.add(blob_id)

        raw_path = entry["path"]
        if not isinstance(raw_path, str) or "\\" in raw_path:
            errors.append(f"{prefix}: path must be a forward-slash relative path")
            continue
        rel_path = PurePosixPath(raw_path)
        if (
            rel_path.is_absolute()
            or ".." in rel_path.parts
            or not rel_path.parts
            or rel_path.as_posix() != raw_path
        ):
            errors.append(f"{prefix}: unsafe or non-normalized path {raw_path!r}")
            continue
        if raw_path in seen_paths:
            errors.append(f"{prefix}: duplicate path {raw_path!r}")
            continue
        seen_paths.add(raw_path)

        sha = entry["sha256"]
        if not isinstance(sha, str) or not HEX64.fullmatch(sha):
            errors.append(f"{prefix}: sha256 must be 64 lowercase hex characters")

        size = entry["size_bytes"]
        if type(size) is not int or size <= 0:
            errors.append(f"{prefix}: size_bytes must be a positive integer")

        source_url = entry["source_url"]
        if not isinstance(source_url, str) or not source_url.startswith("https://"):
            errors.append(f"{prefix}: source_url must be an https URL")

        if entry["redistribution"] != "user-supplied-only":
            errors.append(f"{prefix}: redistribution must be user-supplied-only")

        license_value = entry["license"]
        if isinstance(license_value, str):
            lowered = license_value.strip().lower()
            if lowered in {"unknown", "tbd", "none", "n/a"}:
                errors.append(f"{prefix}: license must describe the actual terms")

        for field in ("ipsw_product", "ipsw_version", "ipsw_build", "role"):
            if not isinstance(entry[field], str):
                errors.append(f"{prefix}: {field} must be a string")

        target = (blobs_dir / Path(*rel_path.parts)).resolve()
        if target != blobs_dir and blobs_dir not in target.parents:
            errors.append(f"{prefix}: path escapes blobs directory: {raw_path!r}")
            continue

        stats["listed"] += 1
        if not target.exists():
            errors.append(f"{prefix}: listed file is missing: {raw_path}")
            continue
        if not target.is_file():
            errors.append(f"{prefix}: listed path is not a file: {raw_path}")
            continue
        actual_size = target.stat().st_size
        if type(size) is int and actual_size != size:
            errors.append(
                f"{prefix}: size mismatch for {raw_path}: manifest {size}, actual {actual_size}"
            )
        if isinstance(sha, str) and HEX64.fullmatch(sha):
            actual_sha = sha256_file(target)
            if actual_sha != sha:
                errors.append(
                    f"{prefix}: sha256 mismatch for {raw_path}: manifest {sha}, actual {actual_sha}"
                )
            elif actual_size == size:
                stats["matched"] += 1
                stats["bytes"] += actual_size

    actual = {
        path.relative_to(blobs_dir).as_posix()
        for path in blobs_dir.rglob("*")
        if path.is_file() and path.name != ".gitkeep"
    }
    listed = set(seen_paths)
    for extra in sorted(actual - listed):
        errors.append(f"unlisted file under external/blobs/: {extra}")
    for missing in sorted(listed - actual):
        if not any(missing in e for e in errors if "is missing" in e):
            errors.append(f"listed file is missing: {missing}")

    return errors, stats


def print_result(errors: list[str], stats: dict[str, int]) -> int:
    for error in errors:
        print(f"ERROR: {error}")
    if errors:
        print(f"FAIL: {len(errors)} blob check error(s)")
        return 1
    if stats["listed"] == 0:
        print("OK: blob manifest is empty and external/blobs has no files")
    else:
        print(
            f"OK: {stats['matched']}/{stats['listed']} blobs matched "
            f"({stats['bytes']} bytes); no unlisted files"
        )
    return 0


def base_manifest(entry: dict[str, object]) -> dict[str, object]:
    return {
        "schema": 1,
        "policy": {
            "commit_blobs": False,
            "allowed_redistribution": ALLOWED_REDISTRIBUTION,
        },
        "blobs": [entry],
    }


def self_test() -> int:
    passed = 0
    try:
        with tempfile.TemporaryDirectory(prefix="a13-blob-test-") as temp:
            root = Path(temp)
            blobs_dir = root / "blobs"
            blobs_dir.mkdir()
            blob = blobs_dir / "sample.bin"
            blob.write_bytes(b"local-only test blob\n")
            digest = sha256_file(blob)
            entry: dict[str, object] = {
                "id": "test-blob",
                "path": "sample.bin",
                "sha256": digest,
                "size_bytes": blob.stat().st_size,
                "source_url": "https://example.invalid/source",
                "ipsw_product": "iPhone12,1",
                "ipsw_version": "16.4",
                "ipsw_build": "20E247",
                "license": "test fixture only",
                "redistribution": "user-supplied-only",
                "role": "test",
            }

            errors, stats = validate_manifest(base_manifest(entry), blobs_dir)
            if errors or stats["matched"] != 1:
                raise AssertionError(f"valid fixture failed: {errors}")
            passed += 1

            blob.write_bytes(b"tampered test blob\n")
            errors, _ = validate_manifest(base_manifest(entry), blobs_dir)
            if not any("sha256 mismatch" in error for error in errors):
                raise AssertionError("tamper was not detected")
            passed += 1
            blob.write_bytes(b"local-only test blob\n")

            extra = blobs_dir / "extra.bin"
            extra.write_bytes(b"extra")
            errors, _ = validate_manifest(base_manifest(entry), blobs_dir)
            if not any("unlisted file" in error for error in errors):
                raise AssertionError("unlisted file was not detected")
            passed += 1
            extra.unlink()

            blob.unlink()
            errors, _ = validate_manifest(base_manifest(entry), blobs_dir)
            if not any("is missing" in error for error in errors):
                raise AssertionError("missing file was not detected")
            passed += 1
            blob.write_bytes(b"local-only test blob\n")

            bad_entry = dict(entry)
            bad_entry["redistribution"] = "redistributable"
            errors, _ = validate_manifest(base_manifest(bad_entry), blobs_dir)
            if not any("redistribution" in error for error in errors):
                raise AssertionError("bad redistribution policy was not detected")
            passed += 1

            bad_entry = dict(entry)
            bad_entry["path"] = "../escape.bin"
            errors, _ = validate_manifest(base_manifest(bad_entry), blobs_dir)
            if not any("unsafe" in error for error in errors):
                raise AssertionError("path traversal was not detected")
            passed += 1
    except AssertionError as exc:
        print(f"FAIL: blob checker self-test: {exc}")
        return 1
    except OSError as exc:
        print(f"FAIL: blob checker self-test could not run: {exc}")
        return 1

    print(f"OK: blob checker self-test passed ({passed} cases)")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--manifest",
        default=str(ROOT / "manifests/blobs.json"),
        help="path to blobs manifest (default: manifests/blobs.json)",
    )
    parser.add_argument(
        "--blobs-dir",
        default=str(ROOT / "external/blobs"),
        help="directory containing local-only blobs",
    )
    parser.add_argument(
        "--digest",
        metavar="FILE",
        help="print sha256 and size for a file, then exit",
    )
    parser.add_argument(
        "--self-test",
        action="store_true",
        help="run the built-in negative-case tests and exit",
    )
    args = parser.parse_args()

    if args.self_test:
        return self_test()

    if args.digest:
        path = Path(args.digest)
        if not path.is_file():
            print(f"ERROR: not a file: {path}", file=sys.stderr)
            return 2
        print(
            json.dumps(
                {"path": str(path), "sha256": sha256_file(path), "size_bytes": path.stat().st_size},
                indent=2,
            )
        )
        return 0

    manifest_path = Path(args.manifest)
    try:
        data = json.loads(manifest_path.read_text(encoding="utf-8"))
    except OSError as exc:
        print(f"ERROR: cannot read manifest {manifest_path}: {exc}", file=sys.stderr)
        return 2
    except json.JSONDecodeError as exc:
        print(f"ERROR: invalid JSON in {manifest_path}: {exc}", file=sys.stderr)
        return 2

    errors, stats = validate_manifest(data, Path(args.blobs_dir))
    return print_result(errors, stats)


if __name__ == "__main__":
    sys.exit(main())
