# 05 — Reproducibility, inputs, and hashes

## Goal

Make every boot result traceable to exact inputs and build steps. A result is not useful if nobody can tell which iBSS, manifest, kernel commit, or tool produced it.

## Input classes

| Class | Examples | Storage | Control |
|---|---|---|---|
| A. Project source | Scripts, docs, config fragments, patches, stub source | Git | Review and commit hash |
| B. Upstream source | Orchard/Cascadia, m1n1, A13 kernel, AOSP/GSI, tools | Local checkouts or build caches | Pin commit or archive hash in `manifests/upstreams.json` |
| C. Operator-supplied inputs | iBSS, DeviceTree, trust cache, IM4M, Wi-Fi/BT firmware, calibration | `external/blobs/`, never git | SHA-256, size, source version, role in `manifests/blobs.json` |
| D. Build outputs | Kernel, DTB, initramfs, loader payload, vendor image, GSI | `out/`, never git | Hash with `hash_tree.py`; compare two clean builds |
| E. Device evidence | Serial logs, `dmesg`, screenshots, telemetry | `logs/`, never git | Redact identifiers; link run ID to input manifest |

## What is never committed

- Apple firmware, SHSH blobs, IM4M tickets, IPSWs, or calibration data.
- ECID, serial numbers, MAC addresses, Wi-Fi credentials, SSH keys, or Apple account data.
- Full device logs that contain any of the above.
- External exploit source or binaries.
- Build outputs or toolchains.

## Blob manifest

`manifests/blobs.json` is the allow-list for files under `external/blobs/`. The initial manifest is empty. That is correct: the project ships no blobs.

Each entry must contain:

| Field | Meaning |
|---|---|
| `id` | Short stable identifier, for example `n104-ibss-16.4` |
| `path` | Path relative to `external/blobs/`; no absolute path or `..` |
| `sha256` | 64 lowercase hex characters |
| `size_bytes` | Integer greater than zero |
| `source_url` | HTTPS URL for the source page (not a private link) |
| `ipsw_product` | For example `iPhone12,1` |
| `ipsw_version` | Version string, for example `16.4` |
| `ipsw_build` | Build string, for example `20E247` |
| `license` | License or usage note; Apple firmware is `Apple EULA; user-supplied only` |
| `redistribution` | Must be `user-supplied-only` |
| `role` | For example `ibss`, `devicetree`, `trustcache`, `im4m`, `wifi-firmware`, `touch-firmware` |
| `notes` | Optional extraction note; no secrets |

Run the checker:

```bash
python3 scripts/verify_blobs.py
```

The checker:

1. Validates every field and path.
2. Checks that each file exists, has the recorded size, and matches the SHA-256.
3. Rejects any file under `external/blobs/` that is not listed.
4. Rejects duplicate IDs or paths.
5. Passes when both the manifest and the blob directory are empty.

Get a digest to paste into the manifest after a local extraction:

```bash
python3 scripts/verify_blobs.py --digest external/blobs/n104-ibss-16.4/iBSS.n104.RELEASE.im4p
```

Do not register an input whose origin you cannot describe. Do not edit a hash to make a changed file pass. Re-extract it, or add a new entry with a new version and a note.

## Upstream pins

`manifests/upstreams.json` lists the projects that supply code or images. Each entry has a kind, URL, revision, version, license, role, and status.

- `git` entries need a full 40-character commit hash.
- `archive` entries need a SHA-256 of the downloaded archive.
- A status of `unpinned` is allowed in the scaffold but blocks a real build.
- `scripts/verify_pins.py --require` fails if any entry is unpinned or missing a license.

All eight entries were checked against the live sources and pinned on 2026-12-26. The owner decisions behind them are in [07-decisions.md](07-decisions.md).

| Entry | Role | Pin | Note |
|---|---|---|---|
| `orchardlinux-orchard` | A13 device recipes, firmware recipes, boot route data, kernel configs | `b4ed403` | GPL-2.0-or-later with mixed parts |
| `orchardlinux-linux` | A13 kernel and Android-related patches | `a5ff1e5` | 7.4.0; GPL-2.0 WITH Linux-syscall-note |
| `orchardlinux-m1n1` | A13-capable m1n1 loader | `5d9b9a0` | MIT |
| `orchardlinux-tools` | Pinned orchard CLI for M2 build and boot | `64eead0` | Release v0.4.57; GPL-2.0-or-later; host asset hash checked by the loader driver |
| `project-cascadia` | Independent A13 boot path recipe and lab tooling | `317cc32` | GPL-2.0 |
| `hoolock-linux-t8030` | A13 kernel baseline referenced by public work | `958481f` | GPL-2.0 WITH Linux-syscall-note |
| `usbliter8-mirror` | External entry tool; not vendored | `479dbbf` | No license; owner personal-use decision D-002; court injunction on record |
| `aosp-gsi` | Android 16 stable AOSP ARM64 GSI, build BP2A.250605.031.A3 | archive SHA-256 `82277143…` | Verified against the published checksum; spot-checked 16 KiB ELF alignment |

Pin both A13 baselines until one is selected. Do not mix commits from Orchard and Cascadia inside one boot payload without recording every source.

## Toolchain pins

Record the exact versions used. Public A13 work gives these reference values:

| Tool | Public reference | Note |
|---|---|---|
| orchard CLI | v0.4.57, tools commit `64eead0` | Downloaded by `build-drivers/loader.sh` from the pinned release; SHA-256 checked for Linux x86_64, Linux aarch64, and macOS. Reports `orchard 0.4.57 (64eead0d120b)`. Also fetched and hash-checked by `build-drivers/kernel.sh --boot` for the M3A handoff. Pins live in `build-drivers/boot-pins.sh`, shared by both drivers; `scripts/verify_boot_pins.py` checks them against `manifests/upstreams.json`. |
| m1n1 (ibss Mach-O) | `m1n1-idevice.macho`, Orchard release `dev-20261225.2229` | SHA-256 `211c6ac268ecc7ec9661a49c7fa20345fdb7e5557269076c77a8281896eaa7a4`, 1,114,112 bytes; same build as m1n1 source `5d9b9a0`; passed to `orchard run --m1n1` by `build-drivers/loader.sh`. `build-drivers/kernel.sh --boot` uses the same pin from the shared `build-drivers/boot-pins.sh` for the M3A Linux handoff. |
| `ipsw` | 3.1.714 | Cascadia reports that this version adds an IMG4 compression record that its pack step repairs. Treat other versions as a new variable. |
| Pico SDK | 2.2.0, commit `a1438dff1d38bd9c65dbd693f0e5db4b9ae91779` | From the `usbliter8` README, only if the project builds the tool itself after license review. |
| ARM toolchain | 15.2.Rel1 | From the `usbliter8` README. |
| m1n1 build | Clang and Rust versions from the pinned upstream | Cascadia notes clang 19 in its container and Homebrew LLVM on macOS. |
| Linux kernel build | `OrchardLinux/linux` `a5ff1e5` (7.4.0), `orchard_apple16k_defconfig` SHA-256 `70b478d2…`, clang-19 from the toolchain container below | `build-drivers/kernel.sh` checks the commit, defconfig hash, and compiler major version 19; image ID and `clang-19 --version` go in `out/kernel/build-info.txt`. No local patches yet. |
| Kernel toolchain container | `OrchardLinux/orchard` `b4ed403` `kernel/Containerfile` + `kernel/install-toolchain` → local tag `a13-kernel-toolchain:b4ed403` | Debian bookworm packages: clang-19, lld-19, llvm-19, gcc, binutils-aarch64-linux-gnu, libc6-dev-arm64-cross, libgcc-12-dev-arm64-cross, make, dtc, bc, bison, flex, cpio, kmod, libelf-dev, libssl-dev, xz-utils, zstd, ca-certificates, git, ccache, python3. Caveat: `debian:bookworm` tag and apt packages are not digest-pinned; record the image ID. |
| M3A BusyBox | Orchard release `dev-20261225.2229` `tool-components.tar.gz` | Archive SHA-256 `30e051ef4c0dd5a95b8e78338dbec493afefd7b66e70401fd2a7cffa1c2c0fbd`; inner `components/boot/busybox` SHA-256 `61781806ad3650b0b9d2b3fc6971e2bffdca967af1a95375abd0578bafff14fb`, 1,846,504 bytes, static AArch64 ELF64, `PT_LOAD` aligned to 64 KiB. |
| Initramfs builder | `scripts/mk_initramfs.py` | Deterministic newc + gzip (sorted entries, owner 0:0, mtime 0, gzip mtime 0, no file name). |
| AOSP/GSI build | Pinned AOSP build container or manifest revision | Record image digest and repo manifest revision. |

`scripts/host-doctor.sh` prints the versions it finds. Save the output with each milestone's evidence. It does not install tools.

## Build reproducibility checks

### 1. Scope

Bit-for-bit reproducibility is realistic for our small artifacts: configs, device tree blobs, initramfs, and hash manifests. It is harder for full AOSP/GSI builds. The project should aim for deterministic project artifacts and explain known AOSP differences.

### 2. Hash a tree

```bash
python3 scripts/hash_tree.py out/kernel --output out/kernel/SHA256SUMS
```

Format: one SHA-256 and relative path per file, sorted by path. Symlinks are hashed as `symlink:<target>` without being followed. Directories are not listed.

### 3. Compare two builds

```bash
python3 scripts/hash_tree.py out/build-a --output out/build-a.sha256
python3 scripts/hash_tree.py out/build-b --compare out/build-a.sha256
```

The compare command exits non-zero and lists missing, extra, or changed paths. Run it on two clean builds from the same source and toolchain. Do not compare a rebuild against its own output directory.

### 4. Record the toolchain and environment

For each build, save:

- host OS, kernel, and architecture
- compiler, linker, Rust, `ipsw`, Docker/Podman, and AOSP build image versions
- exact commands
- source commit hashes and dirty-tree status
- input blob manifest hash
- output `SHA256SUMS`
- known differences if any

### 5. Allowed differences

List any accepted difference explicitly. Examples: build timestamps, APK signing blocks, file ordering, or generated version strings. Do not hide a difference by deleting files from the comparison. Fix the source of nondeterminism or record an allow-list with a reason.

### 6. What is expected to vary

- `usbliter8` is racy. The tool and the boot path can fail nondeterministically. That does not excuse changing input hashes.
- Device-specific calibration, MAC addresses, and NVRAM are per-device and must never be part of a shared build.
- Touch calibration can differ by panel. Keep calibration in local inputs and record its hash per run.
- Boot logs include timestamps and device identifiers. Redact before sharing.

## Check matrix

| Check | Command | Blocks |
|---|---|---|
| Repository structure and rules | `python3 scripts/verify_repo.py` | Any work |
| Blob manifest and hashes | `python3 scripts/verify_blobs.py` | M2 and later |
| Blob checker self-test | `python3 scripts/verify_blobs.py --self-test` | CI |
| Upstream pin schema | `python3 scripts/verify_pins.py` | None; warnings only |
| Show unpinned entries | `python3 scripts/verify_pins.py --require` | Every real build |
| Shared Orchard/m1n1 boot pins and M3 kernel pins | `python3 scripts/verify_boot_pins.py` | M2 and M3A boot paths |
| Hash tool self-test | `python3 scripts/hash_tree.py --self-test` | CI |
| Initramfs builder self-test | `python3 scripts/mk_initramfs.py --self-test` | CI |
| Kernel driver state (no network) | `build-drivers/kernel.sh --check` | M3A build host setup |
| Static suite | `scripts/verify.sh` | Commits |
| Host readiness | `scripts/host-doctor.sh` | Host setup |
| Two-build compare | `python3 scripts/hash_tree.py <a> --compare <b>/SHA256SUMS` | Gate G4B and any reproducible artifact claim |

## Supply-chain and security notes

- **External entry tool:** The original `usbliter8` repository and write-up were unavailable when checked. Mirrors exist, but no license file was visible. Record the mirror URL, commit, and UF2 SHA-256. Prefer building from a reviewed source only after the license is clear. Never commit the tool.
- **Orange flags:** An unpinned "latest" download, a changed hash with no new version, a binary with no source, or a request to disable a check are stop signals.
- **Apple inputs:** Verify the IPSW source and version. Extract on the operator's machine. Do not use firmware from an unknown third party.
- **AOSP/GSI:** Keep the repo manifest revision and build image digest. Record signing keys separately; do not reuse production keys.
- **Device calibration:** Extract per device, store locally, and never merge one phone's Wi-Fi calibration into a shared image.
- **Logs:** Use device aliases. Remove ECID and serial numbers. Keep unredacted logs out of git and out of shared chat.

## Failure handling

If a hash check fails:

1. Stop. Do not rebuild on top of the mismatch.
2. Identify whether the input, manifest, tool, or output changed.
3. Re-extract or re-pin if the change is legitimate. Add a new entry if needed.
4. Record the cause and repeat the gate.

If a pin is missing, the build is blocked. Do not "temporarily use main". That is how a result becomes unreproducible.
