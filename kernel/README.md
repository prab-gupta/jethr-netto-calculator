# kernel/ — A13 Linux configuration and patches

This directory holds our kernel config fragments, patch series, initramfs init script, and bootargs for the pinned upstream A13 Linux tree. It does not vendor a kernel tree.

## Baseline requirements

- AArch64 Linux built with **16K pages** (`CONFIG_ARM64_16K_PAGES`).
- No PAC and no BTI, matching the public A13 Linux configuration.
- N104 device tree compatible with `apple,n104`.
- CPU frequency scaling disabled for the first milestones (`cpufreq.off=1` in the public baseline).
- Fixed clocks. No suspend-to-idle in gate tests.
- An initramfs root for M3. No automatic writable NVMe mount.
- USB DWC3 device mode for serial and network.
- `simpledrm` and framebuffer console for display bring-up.
- For M4: binder support, including legacy binder device nodes if first-stage init needs them, plus the page-size- and graphics-memory features Android requires. Add these as reviewed patches, not blind config flips.

## What belongs here

- `configs/n104-16k.fragment` — the reviewed config fragment, once created.
- `patches/NNNN-subsystem-summary.patch` — small patch series with a clear upstream base.
- `initramfs/init` — the M3A RAM-root init script (POSIX sh, BusyBox).
- `bootargs.txt` — the baseline kernel command line for M3A runs.
- `README.md` — build inputs, commit pins, commands, and known limits.

## What does not belong here

- A full kernel source tree.
- Firmware binaries, calibrated data, or device identifiers.
- A 4K config. An Android 16K page kernel is required.
- Unreviewed "make it boot" patches with no explanation.

## Build inputs (pinned)

`build-drivers/kernel.sh` is the M3A kernel driver (decision D-006). It vendors nothing; build state goes under `out/kernel-work/` (gitignored). Its Orchard CLI, Orchard data, and m1n1 boot pins come from `build-drivers/boot-pins.sh`, shared with `build-drivers/loader.sh`.

| Input | Pin | Check in the driver |
|---|---|---|
| Linux source | `OrchardLinux/linux` commit `a5ff1e55eb9992ecd2e7b09dd98b43437b711de9` (7.4.0) | exact commit, Makefile version, defconfig and DTS exist |
| Kernel config | upstream `arch/arm64/configs/orchard_apple16k_defconfig` | SHA-256 `70b478d2b647df867b1fe96fa7234362c7c1dcc4b0662db514477f74512d06ef` |
| Device tree | upstream `arch/arm64/boot/dts/apple/t8030-n104.dts` (compatible `apple,n104`) | DTB has FDT magic and the `apple,n104` string |
| Toolchain | `OrchardLinux/orchard` `b4ed403` `kernel/Containerfile` + `kernel/install-toolchain`: Debian bookworm with clang-19, lld-19, llvm-19, gcc, cross binutils/libc, make, dtc, bc, bison, flex, cpio, kmod, libelf-dev, libssl-dev, xz-utils, zstd | local image `a13-kernel-toolchain:b4ed403`; `clang-19 --version` must be 19.x; `ld.lld-19`, `make`, `dtc`, `bc` checked; image ID and compiler string recorded in `out/kernel/build-info.txt` |
| BusyBox | Orchard release `dev-20261225.2229` asset `tool-components.tar.gz` | archive SHA-256 `30e051ef4c0dd5a95b8e78338dbec493afefd7b66e70401fd2a7cffa1c2c0fbd`; inner `components/boot/busybox` SHA-256 `61781806ad3650b0b9d2b3fc6971e2bffdca967af1a95375abd0578bafff14fb`, 1,846,504 bytes, static AArch64 ELF64, `PT_LOAD` aligned to 64 KiB |
| Init and bootargs | repo `kernel/initramfs/init`, `kernel/bootargs.txt`, `scripts/mk_initramfs.py` | deterministic newc + gzip (sorted entries, owner 0:0, mtime 0, gzip mtime 0 and no name) |

The driver runs Orchard's make lines inside the container: `LLVM=-19 ARCH=arm64`, defconfig `orchard_apple16k_defconfig`, then `LOCALVERSION="-orchard-apple-16k" DTC_FLAGS=-@ Image.gz dtbs`. It applies no local patches.

Known caveat: the base image tag `debian:bookworm` and the Debian apt packages in the pinned Containerfile are not digest-pinned. The driver records the local image ID and compiler string in `out/kernel/build-info.txt`. Two clean builds with the same image must be compared with `hash_tree.py`; that check has not run yet (`UNVERIFIED`).

## Build outputs

A real kernel build produces:

```text
out/kernel/Image
out/kernel/t8030-n104.dtb
out/kernel/config.gz
out/kernel/initramfs.cpio.gz
out/kernel/bootargs.txt
out/kernel/SHA256SUMS
out/kernel/build-info.txt
```

The driver refuses to continue unless the built `.config` has `CONFIG_ARM64_16K_PAGES=y`, `CONFIG_DRM_SIMPLEDRM=y`, `CONFIG_USB_DWC3=y`, `CONFIG_USB_GADGET=y`, `CONFIG_USB_CONFIGFS=y`, `CONFIG_USB_CONFIGFS_ACM=y`, and both `CONFIG_ARM64_PTR_AUTH` and `CONFIG_ARM64_BTI` are not set.

The M3A initramfs runs from RAM only. `kernel/initramfs/init` mounts proc, sysfs, devtmpfs, devpts, tmpfs, and configfs; points `/proc/sys/kernel/modprobe` at `/bin/false`; sets up an ACM-only USB gadget (Orchard's recovery USB recipe, reduced to `acm.usb0`); and starts shells on `/dev/console` and `/dev/ttyGS0`. It does not mount or write NVMe.

## Commands

```bash
scripts/build.sh kernel --dry-run       # check pins and blobs without building
build-drivers/kernel.sh --check         # static checks + host/tool/boot-tool state, no network
scripts/build.sh kernel                 # build; needs Podman or Docker and network
build-drivers/kernel.sh --boot          # device day: verify out/kernel/ and run the M3A handoff
```

`scripts/build.sh kernel` runs the repo, pin, and blob checks and then calls `build-drivers/kernel.sh`. The build fails closed with exit 2 before any network fetch when neither Podman nor Docker is available. It also exits 2 on an unusable engine, a pin or hash mismatch, a failed config check, or a failed output check.

`build-drivers/kernel.sh --boot` needs no container engine. It verifies `out/kernel/` against `SHA256SUMS` and the current pins (build-info, N104 DTB, bootargs), fetches or checks the pinned Orchard CLI, Orchard data, and m1n1 Mach-O, and runs `orchard run --boot ibss --device n104 --m1n1 <pinned>` with the built kernel, DTB, initramfs, and bootargs. It exits 2 before any device access on a missing or stale output or a pin or hash mismatch, and passes Orchard's device/USB exit code through (10 = unsupported/USB, 3 = no device, 5 = device not in pwned DFU in time). Only `--boot` touches a phone, and it never mounts storage on it. Device-day steps are in [lab/m3-runbook.md](../lab/m3-runbook.md).

## Status

- Kernel baseline is pinned (`OrchardLinux/linux` 7.4.0); no local patches exist yet.
- Host checks done on 2026-12-26 on a cloud host with no Podman, Docker, clang, or USB: syntax checks, `scripts/mk_initramfs.py --self-test`, two deterministic initramfs builds with the pinned BusyBox, `--check`, fail-closed build, `scripts/build.sh kernel --dry-run`, and `scripts/verify.sh` pass. `--boot` exits 2 before any fetch when `out/kernel/` is missing and rejects a tampered output. With a synthetic test payload (not a real kernel) and the cached pinned tools, the driver verified them and invoked the pinned Orchard CLI, which exited 10 (no USB support on the cloud host); the driver passed the code through.
- The kernel has **not** been built here and **not** booted on the lab unit. All device behavior is `UNVERIFIED`.
- For the exact gate criteria, see [docs/03-milestones.md](../docs/03-milestones.md), M3A through M4B.
