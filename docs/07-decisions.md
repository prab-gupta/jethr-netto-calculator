# 07 — Decision log

Owner decisions and the checked facts behind them. Add a new ID for each change. Do not rewrite an old decision.

## D-001 — Owner and M0 record (2026-12-26)

- **Owner and operator:** the repository owner (self-identified on 2026-12-26).
- **Project type:** personal research project on an owned iPhone 11 (`iPhone12,1` / N104 / A13). The scope and non-goals in [00-scope.md](00-scope.md) stand unchanged.
- **Device count:** one N104 is planned at first. The owner accepts the single-device risk in writing here (M0 allows this when no spare exists). Use the plan's test counts and stop rules strictly.
- **Device register:** [lab/device-register.md](../lab/device-register.md). Fill it on first connection. Aliases only; never serial numbers or ECID.

**Stop rules for every run:**

- Battery temperature limit: **45 °C**. Stop on unusual heat, odor, smoke, swelling, or a lifted screen.
- Start charge: **30–80 %**. Do not leave the phone on cable for days.
- Storage: RAM root and read-only NVMe only. Stop on any sign of a write to firmware, calibration, syscfg, or iOS data.
- Stop after two cold-start sessions in a row fail at the same stage, or after an unrecoverable recovery/DFU loop.
- Stop on any idea that needs a new exploit, a forged manifest, SEP work, or a modem probe. These are out of scope.
- After each session, power-cycle without the board and confirm that stock iOS boots.

| M0 item | State on 2026-12-26 |
|---|---|
| Owner signs scope and stop rules | Recorded here |
| Devices reserved | `N104-01` to register at first connection; single-device risk accepted |
| Entry-tool status | Approved for M2 by owner (D-002) |
| Lab thresholds written | Recorded above |
| Device quarantine | To confirm on connection: no SIM, Apple ID signed out, Find My off, device erased |

## D-002 — Entry tool: `usbliter8` as an external tool (2026-12-26)

- **Decision:** use `usbliter8` from the `JoshAtticus/usbliter8` mirror as the external DFU entry tool. The owner accepts personal use on the owned device and accepts the risk. This is the owner's decision, not a legal clearance.
- **Facts on record:** neither mirror (`JoshAtticus/usbliter8`, `Elcomsoft/usbliter8`) has a license file. The Apple Wiki records a US court preliminary injunction of 21 July 2026 that orders Paradigm Shift to remove the public write-up, source, and references. Keep the tool out of this repository: no source, no firmware, no code copy. Local copies live under `external/usbliter8/` (gitignored).
- **Pin:** `JoshAtticus/usbliter8` main at `479dbbf4ad80e4a454e0779d1b4d1ec5eb0d7bd5`, release `rp2350`. Board image SHA-256 values are in [loader/entry-tool.md](../loader/entry-tool.md).
- **Why this mirror:** it carries UF2 images for all four tested RP2350 board types (Pico 2, Pimoroni TINY2350, Waveshare RP2350 USB-A, Waveshare RP2350 Zero). RP2040 does not work on A13.
- **Gate status:** entry tool approved for M2 by the owner. OQ-01 is resolved for this project by owner decision; the license stays uncleared.

## D-003 — IPSW route: 18.6.2 / 22G100 with the OrchardLinux route (2026-12-26)

- **Decision:** primary route is the OrchardLinux A13 boot route: `usbliter8` → iBSS from **iOS 18.6.2 / 22G100** (patched with the A12 anchor patcher) → m1n1 → OrchardLinux Linux 7.4.0. Fallback route is Project Cascadia's iOS **16.4 / 20E247** iBSS route.
- **Why 18.6.2 is primary:**
  - Orchard's A13 bring-up notes say the 18.6.2 / 22G100 iBSS is **not encrypted** on the A13, while the 16.4 iBSS is.
  - The pinned `OrchardLinux/orchard`, `OrchardLinux/linux` (7.4.0), and `OrchardLinux/m1n1` trees are the current A13 baseline and use this route.
  - Orchard reports a first N104 RAM boot on this route with `simpledrm`, touch, Wi-Fi, Bluetooth, and read-only NVMe.
- **Keep Cascadia 16.4 as fallback:** it is an independent working N104 route with its own tooling (`./cascadia iphone11 …`). Do not mix its inputs with the Orchard route.
- **Inputs needed on device day (operator-supplied):**
  - `iPhone12,1` IPSW for 18.6.2 / 22G100 (Apple CDN link is in `docs/references.md` lineage; both 18.6.2 and 16.4 are unsigned on ipsw.me as of 2026-12-26).
  - A **saved `iPhone12,1` SHSH blob** whose IM4M has `rdtr`, `rtsc`, and `rkrn` (`rdsk` if a ramdisk is used). It cannot be made up. Without it the chain stops at M1.
- **Addendum (2026-12-26, host check; see D-005):** the pinned `orchard` CLI builds the full N104 boot set from Apple's 18.6.2 / 22G100 files with its bundled, checked chip manifest (the A13 borrows the A11 manifest, as the A12 does). A saved `iPhone12,1` SHSH is therefore optional for the Orchard route: pass a saved IM4M with `IM4M_FILE`, or register it as an `im4m` role in a local `manifests/blobs.json`. Keep a saved SHSH if available. Device results remain `UNVERIFIED`.
- **Gate status:** route chosen (OQ-04). A boot set builds on the host (D-005); nothing has been booted on a phone yet, so all device results stay `UNVERIFIED`.

## D-004 — Android 16 GSI (2026-12-26)

- **Decision:** base system image is the Android 16 stable **AOSP ARM64** GSI, build **BP2A.250605.031.A3** (build 13578795), file `aosp_arm64-exp-BP2A.250605.031.A3-13578795-82277143.zip`.
- **Why this build:**
  - It is on the official Android 16 GSI release page with a published SHA-256. The downloaded archive matched it byte for byte.
  - AOSP ARM64 (no GMS) is 915,606,688 bytes. The GMS variant is about 1.66 GB and adds Google services that this research image does not need.
  - It is 64-bit, page-size-agnostic Android 16. A spot check of boot-path ELF files from `system.img` (`init`, `servicemanager`, `surfaceflinger`, `adbd`, `logd`, `vold`, `libandroid_runtime.so`, `libui.so`) shows every `PT_LOAD` segment with `p_align` `0x4000` (16 KiB).
- **Pinned SHA-256:** `8227714351abe504eb27920d0e95c1b672722d2b7c9c9610dad2aee768624add`.
- **Local copy:** `external/aosp-gsi/aosp_arm64-exp-BP2A.250605.031.A3-13578795-82277143.zip` (gitignored).
- **License note:** the download page carries the Android 16 GSI License Agreement (Google). Use it for research on the owned device; do not redistribute it from this repository.
- **Still open:** a full ELF alignment and 64-bit audit of all boot-path files is a G4B gate item (OQ-13). No Android image is built yet.

## D-005 — M2 loader driver and Orchard CLI pin (2026-12-26)

- **Decision:** M2 uses one reviewed driver, `build-drivers/loader.sh` (called by `scripts/build.sh loader`). It pins the Orchard CLI, Orchard data, and m1n1 Mach-O, builds the N104 boot set, writes `out/loader/payload/` and `out/loader/SHA256SUMS`, and with `--boot` runs `orchard run --boot ibss --bare --device n104 --m1n1 <pinned m1n1-idevice.macho>` on the attached phone.
- **Pins:**
  - Orchard CLI: `OrchardLinux/tools` commit `64eead0d120bf3f1c2779ed0c4df582ea017a6e7`, release `v0.4.57` (`orchard 0.4.57 (64eead0d120b)`), GPL-2.0-or-later. The driver downloads the release asset for the host (Linux x86_64, Linux aarch64, or macOS) and checks its SHA-256 before use.
  - Orchard data: `OrchardLinux/orchard` commit `b4ed40327ba58154fc692c851d601994080092a2` (already pinned).
  - m1n1 Mach-O: `m1n1-idevice.macho` from the matching Orchard build release `dev-20261225.2229` (orchard `b4ed403`, m1n1 source `5d9b9a0`, linux `a5ff1e5`), 1,114,112 bytes, SHA-256 `211c6ac268ecc7ec9661a49c7fa20345fdb7e5557269076c77a8281896eaa7a4`. The driver downloads it, checks SHA-256, size, and 64-bit arm64 Mach-O header, and passes it with `--m1n1`.
- **Shared boot pins (2026-12-26):** the Orchard CLI, Orchard data, and m1n1 Mach-O pins live once in `build-drivers/boot-pins.sh`. `build-drivers/loader.sh` and `build-drivers/kernel.sh --boot` both source it. `scripts/verify_boot_pins.py`, run by `scripts/verify.sh`, checks the values against `manifests/upstreams.json` and fails if either driver defines a shared pin itself. Host check on 2026-12-26: `scripts/verify.sh` passed; in a scratch copy, a changed pin, a local redefinition, and a removed source line each failed the check.
- **Host check (2026-12-26, no phone):** `build-drivers/loader.sh --prepare` on Linux x86_64 fetched the pinned CLI, data, and m1n1, then `orchard fw build n104 --chain iboot` built 5 boot files from Apple's 18.6.2 / 22G100 CDN data (1,715,455 bytes fetched): `ibss.img4`, `ibss.raw`, `devicetree.img4`, `trustcache.img4`, `im4m.der`. It used the bundled chip manifest. The output hashes are in the local `out/loader/SHA256SUMS`. Repeat runs must give the same hashes; the device result stays `UNVERIFIED`.
- **Run inputs check (2026-12-26, from the pinned tools source `64eead0`):**
  - Boot firmware: `orchard run` builds the N104 iboot chain from the pinned data catalog (`--data` local checkout, `b4ed403`): Apple 18.6.2 / 22G100 files, keys from the board data or cache, and the default chip manifest from the CLI's embedded table (`0x8030` borrows `0x8015`, SHA-256 `f60f1a7e963a6b42ee534fc8ebafd4eb6e16762e647fe38aa3a7b87da0fc3479`, fetched from `HoolockLinux/remote_boot` commit `e254a58` and hash-checked).
  - m1n1: for the ibss route, `ibss::start_with()` always calls `orchard_file("m1n1-idevice.macho")`, which resolves Orchard's newest dev build through the `dev/latest.json` pointer and its `SHA256SUMS` (even when `--m1n1` is given). Without `--m1n1`, the m1n1 sent is that moving build's file (hash-checked, version unpinned). With `--m1n1`, the bytes sent are the pinned local Mach-O. Orchard still makes the unused published-file lookup and fetch. N104 is single-stage (`stages = ["iBSS"]`), so there is no `monitor-stub.macho` fetch. On 2026-12-26 the pointer named `dev-20261225.2229`, the pinned build.
  - IM4M override scope: `--im4m` on `fw build` changes `out/loader/payload` only. `orchard run --im4m` is hidden and requires `--apple-ramdisk`, so `--boot` always signs with the pinned chip manifest. The driver prints a note when an override is set.
- **Override checks (2026-12-26):** `IM4M_FILE` with a real manifest and a local `im4m` blob registered in `manifests/blobs.json` (real schema: `schema`, `policy`, `blobs`; role `im4m`) both built the payload with identical hashes. A missing file, a missing blob, and two `im4m` entries all failed closed with a clear error.
- **Modes:** `--prepare` builds the payload and fetches the pinned m1n1 Mach-O (default, no device access), `--check` reports the pinned tool, data, m1n1, and payload state without network, `--boot` prepares then starts m1n1 on the phone.
- **Not yet tested:** `--boot` with a phone. The cloud host has no USB; the pinned CLI accepted `run --boot ibss --bare --device n104 --m1n1 <file>` and stopped at USB enumeration. First real run is M2 device day per [lab/m2-runbook.md](../lab/m2-runbook.md).

## D-006 — M3 kernel driver: pinned Orchard kernel and toolchain container (2026-12-26)

- **Decision:** M3A uses one reviewed driver, `build-drivers/kernel.sh` (`scripts/build.sh kernel`). It builds Linux 7.4.0 for apple-16k with the upstream N104 DTB and the M3A initramfs, in a local toolchain container built from the pinned Orchard `kernel/Containerfile`, and writes `out/kernel/` with `SHA256SUMS` and `build-info.txt`.
- **Pins:**
  - Linux source: `OrchardLinux/linux` `a5ff1e55eb9992ecd2e7b09dd98b43437b711de9` (Makefile 7.4.0), the source named in release `dev-20261225.2229`. This is the project pin in `manifests/upstreams.json`; do not follow Orchard main.
  - Config and DTB: upstream `arch/arm64/configs/orchard_apple16k_defconfig` (SHA-256 `70b478d2b647df867b1fe96fa7234362c7c1dcc4b0662db514477f74512d06ef`, 637 lines) and `arch/arm64/boot/dts/apple/t8030-n104.dts` (compatible `apple,n104`). No local patches in M3A.
  - Build commands: Orchard's exact make lines with `LLVM=-19 ARCH=arm64`, `LOCALVERSION="-orchard-apple-16k"`, `DTC_FLAGS=-@`, targets `Image.gz dtbs`, run inside the pinned container.
  - Toolchain: `OrchardLinux/orchard` `b4ed403` `kernel/Containerfile` + `kernel/install-toolchain` → `debian:bookworm` with `clang-19`, `lld-19`, `llvm-19`, `gcc`, cross binutils/libc, `make`, `dtc`, `bc`, `bison`, `flex`, `cpio`, `kmod`, `libelf-dev`, `libssl-dev`, `xz-utils`, `zstd`, `ca-certificates`, `git`, `ccache`, `python3`. The driver builds image tag `a13-kernel-toolchain:b4ed403`, requires `clang version 19.`, checks `ld.lld-19`, `make`, `dtc`, `bc`, and records the image ID and compiler string in `out/kernel/build-info.txt`.
  - BusyBox: `components/boot/busybox` from Orchard release `dev-20261225.2229` asset `tool-components.tar.gz` (SHA-256 `30e051ef4c0dd5a95b8e78338dbec493afefd7b66e70401fd2a7cffa1c2c0fbd`); BusyBox SHA-256 `61781806ad3650b0b9d2b3fc6971e2bffdca967af1a95375abd0578bafff14fb`, 1,846,504 bytes, static AArch64 ELF64, `PT_LOAD` aligned to 64 KiB.
- **Initramfs and bootargs:** new `kernel/initramfs/init` (POSIX sh) and deterministic newc+gzip builder `scripts/mk_initramfs.py`. Init mounts proc, sysfs, devtmpfs, devpts, tmpfs, and configfs; leaves storage untouched; sends module autoload to `/bin/false`; sets up an ACM-only USB gadget (Orchard's recovery USB recipe, reduced to `acm.usb0`); and runs shells on `/dev/console` and `/dev/ttyGS0`. `kernel/bootargs.txt` holds the baseline line: `console=tty0 loglevel=7 rdinit=/init` (Orchard's RAM payload defaults) plus `earlycon=applefb cpufreq.off=1` from our plan.
- **Fail-closed rules:** no Podman and no Docker → exit 2 before any network fetch. Unusable engine, missing pin, hash mismatch, failed config check, or failed output check → exit 2. `--check` reports state without network. The driver never cleans `out/kernel-work/` and never touches a phone in build mode.
- **Boot mode (2026-12-26):** `build-drivers/kernel.sh --boot` verifies `out/kernel/` against `SHA256SUMS` and the current pins (build-info Linux, defconfig, and BusyBox pins; DTB FDT magic and `apple,n104`; bootargs equal to `kernel/bootargs.txt`). It exits 2 before any fetch or device access if an output is missing, stale, or different. It then checks or fetches the pinned Orchard CLI `v0.4.57` (tools `64eead0`, host asset SHA-256 and version text), Orchard data `b4ed403`, and pinned m1n1 Mach-O (`m1n1-idevice.macho`, SHA-256, size, Mach-O header) — the same pins as D-005, from the shared `build-drivers/boot-pins.sh` — and runs `orchard run --boot ibss --device n104 --m1n1 <pinned>` with `--kernel out/kernel/Image --dtb out/kernel/t8030-n104.dtb --initramfs out/kernel/initramfs.cpio.gz --bootargs <out/kernel/bootargs.txt>`. It needs no container engine and does not rebuild. Blocked checks exit 2; Orchard device/USB exit codes are passed through (10, 3, 5) with the same log hints as the M2 driver.
- **Caveats:** the `debian:bookworm` tag and Debian apt packages in the pinned Containerfile are not digest-pinned, so bit-for-bit reproducibility across image rebuilds is not guaranteed; the image ID is recorded per build. The container build path has not run on a host with Podman or Docker yet.
- **Host check (2026-12-26, cloud host without Podman, Docker, or clang):** `bash -n`, `sh -n`, `scripts/mk_initramfs.py --self-test`, two deterministic initramfs builds with the pinned BusyBox (identical SHA-256), `--check` (exit 0, engine reported missing), `build-drivers/kernel.sh` and `scripts/build.sh kernel` (exit 2, clear message, no fetch), `scripts/build.sh kernel --dry-run` (exit 0), and `scripts/verify.sh` pass. `--boot` exits 2 before any fetch when `out/kernel/` is missing, rejects a tampered output, and, with a synthetic test payload and the cached pinned tools, verified them and invoked the pinned Orchard CLI, which exited 10 (no USB support on the host); the driver passed the code through. The kernel was **not** built here and **not** booted on a phone: all device results stay `UNVERIFIED`.

## Open items before the first device run

1. Install host tools on the machine that will drive the phone. The M2 loader driver needs only Python 3, `git`, `curl`, and network for the pinned fetches. The M3 kernel driver needs Podman or Docker (the clang-19 toolchain runs inside the container) plus Python 3, `git`, `curl`, `tar`, and network for the pinned fetches. Later stages need `ipsw` 3.1.714, `irecovery`, `dtc`, and clang/Rust (see `docs/06-open-questions-and-lab.md`).
2. Optional on the Orchard route: a saved `iPhone12,1` SHSH blob (D-003 addendum). Keep it if available.
3. Register `N104-01` in [lab/device-register.md](../lab/device-register.md) and confirm CPID `0x8030`, BDID `0x04`.
4. Flash the RP2350 board with the matching UF2 from [loader/entry-tool.md](../loader/entry-tool.md) and record which board it is.
5. Run `scripts/build.sh loader` to prepare the payload, then follow [lab/m2-runbook.md](../lab/m2-runbook.md) and run `build-drivers/loader.sh --boot`.
