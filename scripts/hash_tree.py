#!/usr/bin/env python3
"""Create or compare deterministic SHA-256 manifests for a build output tree."""

from __future__ import annotations

import argparse
import fnmatch
import hashlib
import sys
import tempfile
from pathlib import Path

MAGIC = "# hash_tree v1"
HEX64_CHARS = set("0123456789abcdef")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def entry_digest(path: Path) -> str:
    if path.is_symlink():
        target = str(path.readlink()).encode("utf-8", "surrogateescape")
        return hashlib.sha256(b"symlink:" + target).hexdigest()
    return sha256_file(path)


def build_manifest(target: Path, excludes: list[str]) -> dict[str, str]:
    target = target.resolve()
    if not target.is_dir():
        raise NotADirectoryError(f"not a directory: {target}")

    entries: dict[str, str] = {}
    for path in sorted(target.rglob("*"), key=lambda item: item.relative_to(target).as_posix()):
        rel = path.relative_to(target).as_posix()
        if any(fnmatch.fnmatch(rel, pattern) for pattern in excludes):
            continue
        if path.is_symlink() or path.is_file():
            entries[rel] = entry_digest(path)
    return entries


def format_manifest(entries: dict[str, str]) -> str:
    lines = [MAGIC]
    for rel in sorted(entries):
        lines.append(f"{entries[rel]}  {rel}")
    return "\n".join(lines) + "\n"


def parse_manifest(path: Path) -> dict[str, str]:
    entries: dict[str, str] = {}
    lines = path.read_text(encoding="utf-8").splitlines()
    if not lines or lines[0] != MAGIC:
        raise ValueError(f"{path}: missing {MAGIC!r} header")
    for number, line in enumerate(lines[1:], start=2):
        if not line.strip():
            continue
        digest, separator, rel = line.partition("  ")
        if not separator or len(digest) != 64 or any(ch not in HEX64_CHARS for ch in digest):
            raise ValueError(f"{path}:{number}: malformed manifest line")
        if not rel or rel.startswith("/") or ".." in Path(rel).parts:
            raise ValueError(f"{path}:{number}: unsafe relative path")
        if rel in entries:
            raise ValueError(f"{path}:{number}: duplicate path {rel}")
        entries[rel] = digest
    return entries


def compare(current: dict[str, str], expected: dict[str, str]) -> tuple[dict[str, str], list[str], list[str], list[str]]:
    missing = sorted(set(expected) - set(current))
    extra = sorted(set(current) - set(expected))
    changed = sorted(
        rel for rel in set(current) & set(expected) if current[rel] != expected[rel]
    )
    details = {rel: f"{before} -> {after}" for rel in changed for before, after in [(expected[rel], current[rel])]}
    return details, missing, extra, changed


def self_test() -> int:
    checks = 0
    try:
        with tempfile.TemporaryDirectory(prefix="a13-hash-test-") as temp:
            root = Path(temp)
            first = root / "build-a"
            second = root / "build-b"
            first.mkdir()
            second.mkdir()
            for base in (first, second):
                (base / "kernel").write_bytes(b"kernel image\n")
                (base / "sub").mkdir()
                (base / "sub" / "dtb").write_bytes(b"device tree\n")

            first_entries = build_manifest(first, [])
            second_entries = build_manifest(second, [])
            details, missing, extra, changed = compare(second_entries, first_entries)
            if details or missing or extra or changed:
                raise AssertionError("identical trees were reported as different")
            checks += 1

            manifest = root / "first.sha256"
            manifest.write_text(format_manifest(first_entries), encoding="utf-8")
            parsed = parse_manifest(manifest)
            if parsed != first_entries:
                raise AssertionError("manifest round trip failed")
            checks += 1

            (second / "kernel").write_bytes(b"changed kernel image\n")
            details, missing, extra, changed = compare(build_manifest(second, []), parsed)
            if changed != ["kernel"] or missing or extra:
                raise AssertionError("changed file was not detected correctly")
            checks += 1

            (second / "kernel").write_bytes(b"kernel image\n")
            (second / "extra").write_bytes(b"extra\n")
            details, missing, extra, changed = compare(build_manifest(second, []), parsed)
            if extra != ["extra"] or missing or changed:
                raise AssertionError("extra file was not detected correctly")
            checks += 1

            (second / "extra").unlink()
            (second / "sub" / "dtb").unlink()
            details, missing, extra, changed = compare(build_manifest(second, []), parsed)
            if missing != ["sub/dtb"] or extra or changed:
                raise AssertionError("missing file was not detected correctly")
            checks += 1

            (second / "sub" / "dtb").write_bytes(b"device tree\n")
            excluded = build_manifest(second, ["sub/*"])
            if "sub/dtb" in excluded:
                raise AssertionError("exclude pattern did not work")
            checks += 1

            (second / "link").symlink_to("kernel")
            linked = build_manifest(second, [])
            if "link" not in linked or linked["link"] != hashlib.sha256(b"symlink:kernel").hexdigest():
                raise AssertionError("symlink digest is not deterministic")
            checks += 1
    except AssertionError as exc:
        print(f"FAIL: hash tool self-test: {exc}")
        return 1
    except (OSError, ValueError) as exc:
        print(f"FAIL: hash tool self-test could not run: {exc}")
        return 1

    print(f"OK: hash tool self-test passed ({checks} cases)")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", nargs="?", help="directory to hash or compare")
    parser.add_argument("--output", metavar="FILE", help="write the manifest to FILE")
    parser.add_argument(
        "--compare", metavar="MANIFEST", help="compare target against an existing manifest"
    )
    parser.add_argument(
        "--exclude",
        action="append",
        default=[],
        metavar="GLOB",
        help="exclude paths matching a glob relative to target (repeatable)",
    )
    parser.add_argument("--self-test", action="store_true", help="run built-in tests and exit")
    args = parser.parse_args()

    if args.self_test:
        return self_test()

    if not args.target:
        parser.error("target directory is required unless --self-test is used")
    target = Path(args.target)

    try:
        entries = build_manifest(target, args.exclude)
    except (OSError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    manifest_text = format_manifest(entries)

    if args.output:
        output_path = Path(args.output)
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_text(manifest_text, encoding="utf-8")
        print(f"Wrote {len(entries)} entries to {output_path}")
    elif not args.compare:
        sys.stdout.write(manifest_text)

    if args.compare:
        try:
            expected = parse_manifest(Path(args.compare))
        except (OSError, ValueError) as exc:
            print(f"ERROR: cannot read comparison manifest: {exc}", file=sys.stderr)
            return 2
        details, missing, extra, changed = compare(entries, expected)
        for rel in missing:
            print(f"MISSING: {rel}")
        for rel in extra:
            print(f"EXTRA:   {rel}")
        for rel in changed:
            print(f"CHANGED: {rel} ({details[rel]})")
        if missing or extra or changed:
            print(
                f"FAIL: trees differ: {len(missing)} missing, {len(extra)} extra, "
                f"{len(changed)} changed"
            )
            return 1
        print(f"OK: trees match ({len(entries)} entries)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
