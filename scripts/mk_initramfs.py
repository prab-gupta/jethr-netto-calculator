#!/usr/bin/env python3
"""Build a deterministic newc/gzip initramfs from a staged root directory.

Every entry is sorted by path. Modes are masked to 0755, owners are 0:0,
mtimes are 0, and gzip writes no filename or timestamp, so two builds of
the same input tree give the same bytes.
"""

from __future__ import annotations

import argparse
import gzip
import os
import stat
import sys
import tempfile
from pathlib import Path

MAGIC = b"070701"


def mode_of(path: Path) -> int:
    return path.stat().st_mode & 0o755


def entries(root: Path) -> dict[str, tuple[int, bytes]]:
    if not root.is_dir():
        raise ValueError(f"not a directory: {root}")
    selected: dict[str, tuple[int, bytes]] = {}
    for path in sorted(root.rglob("*"), key=lambda item: item.relative_to(root).as_posix()):
        name = path.relative_to(root).as_posix()
        if path.is_symlink():
            mode, data = stat.S_IFLNK | 0o777, os.readlink(path).encode()
        elif path.is_dir():
            mode, data = stat.S_IFDIR | mode_of(path), b""
        elif path.is_file():
            mode, data = stat.S_IFREG | mode_of(path), path.read_bytes()
        else:
            raise ValueError(f"unsupported initramfs entry: {path}")
        selected[name] = (mode, data)
    return selected


def record(out, inode: int, name: str, mode: int, data: bytes) -> None:
    label = name.encode() + b"\0"
    fields = (inode, mode, 0, 0, 1, 0, len(data), 0, 0, 0, 0, len(label), 0)
    out.write(MAGIC + b"".join(f"{number:08x}".encode() for number in fields))
    out.write(label)
    out.write(b"\0" * (-(110 + len(label)) % 4))
    out.write(data)
    out.write(b"\0" * (-len(data) % 4))


def write(files: dict[str, tuple[int, bytes]], output: Path) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    with output.open("xb") as raw:
        with gzip.GzipFile(fileobj=raw, mode="wb", compresslevel=9, filename="", mtime=0) as out:
            for index, (name, (mode, data)) in enumerate(sorted(files.items()), 1):
                record(out, index, name, mode, data)
            record(out, len(files) + 1, "TRAILER!!!", 0, b"")
            out.write(b"\0" * 512)


def build(root: Path, output: Path) -> int:
    files = entries(root)
    if "init" not in files or not stat.S_ISREG(files["init"][0]) or not files["init"][0] & 0o111:
        raise ValueError(f"{root} has no executable regular /init")
    write(files, output)
    print(f"Built {output} from {len(files)} entries")
    return 0


def read_newc(raw: bytes) -> dict[str, tuple[int, bytes]]:
    found: dict[str, tuple[int, bytes]] = {}
    pos = 0
    while True:
        if raw[pos : pos + 6] != MAGIC:
            raise ValueError("bad newc header magic")
        header = raw[pos : pos + 110]
        if len(header) < 110:
            raise ValueError("short newc header")
        nums = [int(header[6 + i * 8 : 6 + (i + 1) * 8], 16) for i in range(13)]
        mode, filesize, namesize = nums[1], nums[6], nums[11]
        pos += 110
        name = raw[pos : pos + namesize - 1].decode()
        pos += namesize
        pos += (-pos) % 4
        data = raw[pos : pos + filesize]
        pos += filesize
        pos += (-filesize) % 4
        if name == "TRAILER!!!":
            break
        found[name] = (mode, data)
    return found


def self_test() -> int:
    checks = 0
    try:
        with tempfile.TemporaryDirectory(prefix="a13-initramfs-test-") as temp:
            root = Path(temp)
            staged = root / "root"
            (staged / "bin").mkdir(parents=True)
            (staged / "etc").mkdir()
            init = staged / "init"
            init.write_text("#!/bin/busybox sh\necho test\n", encoding="utf-8")
            init.chmod(0o755)
            busybox = staged / "bin" / "busybox"
            busybox.write_bytes(b"busybox fixture\n")
            busybox.chmod(0o755)
            (staged / "etc" / "hostname").write_text("n104-m3a\n", encoding="utf-8")
            (staged / "etc" / "hostname").chmod(0o644)
            (staged / "bin" / "sh").symlink_to("busybox")

            first = root / "a.cpio.gz"
            second = root / "b.cpio.gz"
            build(staged, first)
            build(staged, second)
            if first.read_bytes() != second.read_bytes():
                raise AssertionError("two builds differ")
            checks += 1

            raw = gzip.decompress(first.read_bytes())
            found = read_newc(raw)
            if sorted(found) != ["bin", "bin/busybox", "bin/sh", "etc", "etc/hostname", "init"]:
                raise AssertionError(f"unexpected entries: {sorted(found)}")
            if found["init"][0] != stat.S_IFREG | 0o755 or not found["init"][1].startswith(b"#!/bin/busybox sh"):
                raise AssertionError("init mode or data is wrong")
            if found["bin/sh"][0] != stat.S_IFLNK | 0o777 or found["bin/sh"][1] != b"busybox":
                raise AssertionError("symlink entry is wrong")
            if found["etc/hostname"][0] != stat.S_IFREG | 0o644:
                raise AssertionError("file mode is wrong")
            checks += 1

            missing = root / "missing-init"
            (missing / "bin").mkdir(parents=True)
            try:
                build(missing, root / "none.cpio.gz")
            except ValueError:
                checks += 1
            else:
                raise AssertionError("missing /init was accepted")

            plain = root / "plain-init"
            plain.mkdir()
            (plain / "init").write_text("no exec bit\n", encoding="utf-8")
            (plain / "init").chmod(0o644)
            try:
                build(plain, root / "plain.cpio.gz")
            except ValueError:
                checks += 1
            else:
                raise AssertionError("non-executable /init was accepted")
    except AssertionError as exc:
        print(f"FAIL: initramfs builder self-test: {exc}")
        return 1
    except (OSError, ValueError) as exc:
        print(f"FAIL: initramfs builder self-test could not run: {exc}")
        return 1
    print(f"OK: initramfs builder self-test passed ({checks} cases)")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, help="staged initramfs root directory")
    parser.add_argument("--output", type=Path, help="output .cpio.gz path (must not exist)")
    parser.add_argument("--self-test", action="store_true", help="run built-in tests and exit")
    args = parser.parse_args()

    if args.self_test:
        return self_test()
    if args.root is None or args.output is None:
        parser.error("--root and --output are required unless --self-test is used")
    if args.output.exists():
        parser.error(f"output already exists: {args.output}; choose a new file name")
    try:
        return build(args.root, args.output)
    except (OSError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
