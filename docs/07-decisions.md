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
- **Gate status:** route chosen (OQ-04). No input has been extracted or booted yet; all device results stay `UNVERIFIED`.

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

## Open items before the first device run

1. Install host tools on the machine that will drive the phone: `ipsw` 3.1.714, `irecovery`, `dtc`, Docker/Podman, clang/Rust (see `docs/06-open-questions-and-lab.md`).
2. Have the 18.6.2 / 22G100 IPSW and a saved `iPhone12,1` SHSH blob ready.
3. Register `N104-01` in [lab/device-register.md](../lab/device-register.md) and confirm CPID `0x8030`, BDID `0x04`.
4. Flash the RP2350 board with the matching UF2 from [loader/entry-tool.md](../loader/entry-tool.md) and record which board it is.
5. Follow [lab/m2-runbook.md](../lab/m2-runbook.md) for the M2 session.
