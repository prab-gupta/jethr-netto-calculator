# Handoff — A13 iPhone 11 (N104) research project

This document lets a new operator take over the project. Read it before you touch the device.

## Current state (2026-12-27)

- Branches: `main` and `freebuff/eace2045ad4872024bca7669` include the macOS host-enablement updates (`build-drivers/kernel.sh`, `scripts/build.sh`, `docs/handoff.md`) plus the cloud continuation plan (`docs/09-cloud-continuation-plan.md`) atop `9b24e79`.
- No device work has started. `scripts/build.sh loader` and `orchard fw build` have not been run. All device, boot, USB, display, touch, and storage claims remain `UNVERIFIED`.
- `scripts/verify.sh` exits 0.

### Lab host audit (macOS arm64)

- Host: `Darwin 25.6.0 arm64`, 15 logical CPUs, 24 GiB RAM (`scripts/host-doctor.sh` prints `memory: unknown` on macOS because `/proc/meminfo` is Linux-only), ~1242 GiB free disk after kernel builds.
- Present: `docker` (`/opt/homebrew/bin/docker`, `29.9.2`; daemon started via `open -a Docker`, Docker Desktop `aarch64`, 15 CPUs, ~7.75 GiB RAM), `python3` (`3.9.6` at `~/.azure-cli-venv/bin/python3`), `git` (`/usr/bin/git`), `bash` (`/bin/bash`, GNU bash `3.2.57`), `clang` (`Apple clang 21.0.0`), `cmake` (`4.4.5`).
- Missing: `podman`, `ipsw`, `irecovery`, `dtc`, `rustc`, `cargo`, `ninja`, `picotool`, `repo`.

### Build driver fixes and pre-cached assets

- `build-drivers/kernel.sh` (`ensure_toolchain`): added `-f "$TOOLCHAIN_CTX/Containerfile"` to `"$ENGINE" build` so Docker builds the pinned toolchain container cleanly.
- `build-drivers/kernel.sh` (`src_is_case_insensitive` / `build_kernel`): when the host source directory is case-insensitive (macOS APFS clobbers 13 case-collision groups in `OrchardLinux/linux` `a5ff1e55eb99`, including `xt_TCPMSS.c` vs `xt_tcpmss.c`), mounts `$SRC` read-only at `/host-src`, archives `$LINUX_COMMIT` into `/tmp/src` inside the container's case-sensitive overlayfs (`set -o pipefail`), and compiles from `/tmp/src` (`O=/out`). Linux/case-sensitive behavior is unchanged.
- `scripts/build.sh` (line 106): changed `exec "$driver" "${driver_args[@]}"` to `exec "$driver" ${driver_args[@]+"${driver_args[@]}"}` so bare `scripts/build.sh kernel` works on macOS Bash `3.2.57` under `set -u`.
- Pre-cached `out/kernel-work/tools/m1n1-idevice.macho` from Orchard release `dev-20261225.2229` (`1114112` bytes, SHA-256 `211c6ac268ecc7ec9661a49c7fa20345fdb7e5557269076c77a8281896eaa7a4`, Mach-O arm64 `0xfeedfacf` / `0x100000c`). **Retention caveat:** Orchard retains only a small window of recent dev releases (5-release retention), so `dev-20261225.2229` may disappear upstream — preserve the cached copy locally.
- `build-drivers/kernel.sh --check` reports: `linux source: a5ff1e55...`, `orchard data: b4ed4032...`, `busybox: ok`, `m1n1 Mach-O: ok`, `outputs: ok` (`orchard CLI: not fetched yet`, as expected).

### Two-build kernel verification (host-only; device boot `UNVERIFIED`)

- Both clean builds of Linux `7.4.0` (`a5ff1e55eb9992ecd2e7b09dd98b43437b711de9`, `orchard_apple16k_defconfig`, `t8030-n104.dtb`) succeeded via `bash scripts/build.sh kernel` with 15 jobs (preserving `out/kernel-work/{tools,linux-src,orchard-data}` and wiping `out/kernel` and `out/kernel-work/{build,initramfs-root,payload}` between runs):
  - Build 1: `2026-12-27T14:01:56Z` → `14:03:49Z` (`113s`), exit `0`, image ID `sha256:c598d902991e7b3925bbdc6d4d1dc50d8ffbda4278349b919ea797fe05e03a1f`.
  - Build 2: `2026-12-27T14:03:53Z` → `14:05:43Z` (`110s`), exit `0`, image ID `sha256:ba8180a3e43ba2e70eb8c5118a60700af6cf42b2e79bb9195202764783ee5d26` (image ID differs across `docker build` runs due to BuildKit metadata regeneration).
  - Compiler in both runs: `Debian clang version 19.1.7 (3~deb12u1)`.
  - Harmless container warning observed: `whoami: cannot find name for user ID 501` (container runs `--user 501:20`).
- `out/kernel/SHA256SUMS` comparison (`hash_tree.py out/kernel --exclude SHA256SUMS --exclude build-info.txt --compare` and `diff -u`): `0 missing, 0 extra, 1 changed` (`Image` only).
  - Identical in both runs:
    - `bootargs.txt` (68 B): `39fe2f6afe1932c8fee2b4c107ce4edf622d7f9b5988db5b2bf2c32b829b95a2`
    - `config.gz` (45 K): `b953f02ed13eee0f5577f6cf688dace932c67477b09794f7613cef6dd94a79eb`
    - `initramfs.cpio.gz` (966 K): `6741c165a4631d36ddf7218259316a94adf65d5296224aa8a5d59bb355797548`
    - `t8030-n104.dtb` (26 K): `290e7b20b59d6876cc207488e5e2f7c33f314f9f9ea4467b7ef6ec4da47fdc27`
  - `Image` (both `22854144` bytes):
    - Run 1: `764996547c2abd95bea99be5dc88214b286e426f9bf3e1e46d546a23e2c8db3d`
    - Run 2: `efe467520c872a0a6e830dc9e5b43a7593543bb280429a2263964beec6108fd6`
  - **Diagnosis of `Image` diff:** 62 differing bytes across 9 ranges, all non-reproducibility metadata — 3× container hostname (unset `KBUILD_BUILD_HOST`), 2× build timestamp (unset `KBUILD_BUILD_TIMESTAMP`), 1× GNU build-id note (20 B, derived over the linked kernel), and 3× embedded default initramfs cpio entry mtimes. `KBUILD_BUILD_TIMESTAMP`/`HOST`/`USER` remain unset in this pass.
  - **Post-refactor verification build (`build-drivers/kernel.sh`):** `112s`, exit `0`; `bootargs.txt`, `config.gz`, `initramfs.cpio.gz`, and `t8030-n104.dtb` matched the identical hashes above, and `Image` hashed `8ddc7193e4473c15574081f2055a32980b51e7ee5cdec1ba65824b887ce525c8`.

## What is done

- Plan scaffold, manifests, checkers, shared boot pins (`build-drivers/boot-pins.sh`, verified by `scripts/verify_boot_pins.py`), and two real build drivers (`build-drivers/loader.sh`, `build-drivers/kernel.sh`).
- M1 run-record template in `lab/m1-record-template.md`; M2 and M3 runbooks reviewed with stop rules per D-001 (`1982b17`).
- Commits `57dbf46`..`9b24e79`:
  - `57dbf46`: Add project handoff document.
  - `398542c`: Resolve research-only open questions (`OQ-13`, `OQ-16`, `OQ-19`).
  - `54d67b1`: Fix code review findings.
  - `50c8c7e`: Resolve `OQ-01` and `OQ-18` by owner decision.
  - `9b24e79`: Add research report doc (`docs/08-research-report.md`) and open-question research notes.
- Host verification on macOS arm64: tool audit, Docker `Containerfile` `-f` fix, case-insensitive APFS `/tmp/src` archive fix, Bash 3.2 empty-array fix in `scripts/build.sh`, `m1n1-idevice.macho` pre-cache, two clean Linux `7.4.0` builds compared via `SHA256SUMS`, and post-refactor build verification.

## Key decisions

- D-001 to D-006 in `docs/07-decisions.md`. Owner/operator is the owner. Single-device risk accepted. Stop rules: 45 °C battery, 30–80% charge, RAM root with read-only NVMe, stop after 2 failed sessions, power-cycle and confirm stock iOS.
- D-002: `usbliter8` from `JoshAtticus/usbliter8` mirror, release `rp2350`, not vendored.
- D-003: primary route OrchardLinux, iOS `18.6.2` / `22G100`; fallback Cascadia `16.4` / `20E247`. **Addendum:** a saved `iPhone12,1` SHSH blob is optional on the Orchard host route (uses the bundled, hash-checked `0x8015` chip manifest borrowed by `0x8030`), and required for the Cascadia fallback route. The operator has a saved SHSH blob available for M1 validation (`OQ-05`). Device boot results remain `UNVERIFIED`.
- D-004: GSI Android 16 AOSP ARM64 `BP2A.250605.031.A3`, SHA-256 `8227714351abe504eb27920d0e95c1b672722d2b7c9c9610dad2aee768624add`.
- D-005: M2 driver pins (`orchard` CLI `v0.4.57` / `64eead0`, data `b4ed403`, `m1n1-idevice.macho` `dev-20261225.2229`).
- D-006: M3 driver pins (Linux `7.4.0` / `a5ff1e5`, `orchard_apple16k_defconfig`, `t8030-n104.dtb`, BusyBox `dev-20261225.2229`).

## Research report summary (`docs/08-research-report.md`)

A 9-question research matrix dated 2026-12-26 evaluates public evidence (self-reported upstream claims unless locally confirmed):

| Question | Confidence | Key takeaway |
|---|---|---|
| 1. IM4M for A13 N104 | `low` | `rkrn`/`rdtr`/`rtsc` common; full N104 tag list and live generation `UNVERIFIED`. |
| 2. DCSD serial cable | `low` | 115200 baud seen on other Cascadia platforms; N104 8N1 framing, pinout, and adapter need `UNVERIFIED`. |
| 3. RP2350 `usbliter8` board | `high` (list/modes) / `low` (ranking) | Four tested RP2350 boards (Waveshare RP2350 USB-A recommended); no head-to-head reliability benchmark. |
| 4. DWC3 device mode on A13 | `unverified` | Mainline bindings and USB networking on Linux 7.2 exist; A13/T8030 role-switch/VBUS/OTG quirks `UNVERIFIED`. |
| 5. `simpledrm` on A13 | `low` | N104 framebuffer size, format, rotation, and SurfaceFlinger gaps (vsync, planes) `UNVERIFIED`. |
| 6. A13 touch panel | `low` | Multi-touch works on N104 Linux 7.2; IC part number, DT node, and runtime firmware/personality `UNVERIFIED`. |
| 7. NVMe on A13 under Linux | `unverified` | Internal storage works in Linux 7.2 (erases iOS); Orchard A13 read-only/write-gate/PM notes `UNVERIFIED`. |
| 8. Android graphics without GPU | `low` (composer) / `unverified` (SwANGLE) | `drm_hwcomposer` + `minigbm` or `drmfb-composer`; A13 SwANGLE/LLVMpipe FPS `UNVERIFIED`. |
| 9. Build allow-list (Android 16) | `low` | AOSP `android-6.12/android-base.config`, `memfd`/`CONFIG_DMABUF_HEAPS`; full delta over pinned defconfig `UNVERIFIED`. |

**Report gap:** three list bodies were absent from the supplied report text and remain marked missing in `docs/08-research-report.md`: (1) Section 3 RP2350 documented failure-mode bullets, (2) Section 8 composer/allocator option list, and (3) pre-boot verification checklist items.

## Open questions

Exact split from `docs/06-open-questions-and-lab.md`:

- **Still `UNVERIFIED` (14):** `OQ-02`, `OQ-03`, `OQ-05` through `OQ-12`, `OQ-14`, `OQ-15`, `OQ-17`, `OQ-20`. Device, lab, or build-allow-list work is still needed.
- **Resolved or decided (6):** `OQ-01` (owner decision, D-001/D-002), `OQ-04` (decided, D-003), `OQ-13` (pinned Android 16 GSI `BP2A.250605.031.A3` ELF `p_align >= 16 KiB`), `OQ-16` (Wi-Fi/BT optional, local-only), `OQ-18` (owner decision, D-001), `OQ-19` (no public Android-on-A13 port found).

## Next steps (not started)

- **Mac lab host (operator-owned M1–M3 track):**
  1. Install missing macOS M1 tools: pinned `ipsw` `v3.1.714` (do not install Homebrew's newer version), `libirecovery`, and `dtc`; capture `bash scripts/host-doctor.sh` into `logs/G1-<YYYYMMDD>-<run-id>/host-doctor.txt`.
  2. Complete the M0 device quarantine check (`OQ-03`) alongside read-only DFU identity (`OQ-02`), two-run IPSW + saved SHSH extraction (`OQ-05`), and DeviceTree inspection using `lab/m1-record-template.md`; validate locally with `scripts/verify_blobs.py` and `scripts/verify_pins.py --require` (never commit local `manifests/blobs.json` edits or `external/blobs/`).
  3. Device day per `lab/m2-runbook.md` with `build-drivers/loader.sh --boot`, then `lab/m3-runbook.md` with `build-drivers/kernel.sh --boot`.
- **Cloud session (device-free track):**
  1. Follow `docs/09-cloud-continuation-plan.md` (`C1`–`C5`: close `docs/08-research-report.md` gaps & draft Android 16 kernel config delta `OQ-09`, build full 16K ELF verifier `OQ-13`, formalize `OQ-20` reproducibility allow-list, harden macOS host/runbook scripts, and prep M4A/M4B graphics + `hal-stubs/` checks).

## How to verify the repo

```bash
scripts/verify.sh
```

It must exit 0 before any commit.

## Safety rules

- Do not commit Apple firmware, SHSH, IM4M, IPSW, calibration data, or local `manifests/blobs.json` edits.
- Do not commit exploit source or binaries.
- Do not run device work without the stop rules in D-001.
- Label unverified results `UNVERIFIED`.

## Files to read first

- `docs/07-decisions.md`
- `docs/03-milestones.md`
- `docs/06-open-questions-and-lab.md`
- `docs/08-research-report.md`
- `docs/09-cloud-continuation-plan.md`
- `lab/m1-record-template.md`
- `lab/m2-runbook.md` and `lab/m3-runbook.md`
- `lab/evidence-template.md`
