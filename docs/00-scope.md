# 00 — Scope, non-goals, and evidence rules

## Purpose

Define what the project will do, what it will not do, and how it labels evidence. This keeps the work honest when public claims are stronger than our own lab results.

## Target definition

| Item | Planned value | Status |
|---|---|---|
| Device | iPhone 11, `iPhone12,1`, board `N104` | Public target |
| SoC | Apple A13, `T8030` | Public target |
| DFU identifiers | CPID `0x8030`, BDID `0x04` | Public device data; verify on our unit (`UNVERIFIED`) |
| Memory | 4 GB DRAM | Public device data; verify on our unit (`UNVERIFIED`) |
| Storage | 64 GB or 128 GB NVMe | Public device data; verify on our unit (`UNVERIFIED`) |
| Display | 828 × 1792 logical panel size in the public Linux framebuffer | Public report; verify on our unit (`UNVERIFIED`) |
| Android baseline | AOSP/GSI from the Android 16 generation, pinned at kickoff | Choice for this plan; 16K-page compatibility must be tested (`UNVERIFIED`) |
| Boot style | Tethered over USB; power cycle returns to normal boot | Public path; verify on our unit (`UNVERIFIED`) |

The project deliberately targets only the iPhone 11 `N104`. The iPhone 11 Pro, 11 Pro Max, and iPhone SE (2nd generation) use other boards. Do not assume that their device trees, touch wiring, or Wi-Fi modules are interchangeable.

## Goal

Produce a reproducible, documented research image that:

1. Reaches an `m1n1` console through the published A13 path.
2. Boots a Linux kernel with 16K pages, serial console, framebuffer console, touch input, and USB networking.
3. Boots an AOSP/GSI userland to a launcher on the panel with software rendering.
4. Fails closed for every hardware block that has no safe driver or stub.
5. Leaves a clear evidence trail: input hashes, build pins, boot logs, pass/fail counts, and known limits.

## Non-goals

| Non-goal | Reason |
|---|---|
| Daily-driver ROM or stable phone | No stable DVFS, suspend, power profile, internal audio, camera, cellular, or native display driver is known for A13 Linux. |
| A new BootROM exploit or exploit chain | Out of scope. The project uses a published external entry tool or stops at host work. |
| checkm8 on A13 | checkm8 affects A5 through A11 only. It is not an A13 entry. |
| SEP compromise or bypass | The SEP is a separate secure subsystem. The published A13 entry does not compromise it. Face ID, passcode data, and Apple service keys stay out of reach. |
| Activation Lock bypass or account recovery | Not permitted. Never use the project for a device you do not own. |
| Baseband, calls, SMS, mobile data, emergency calling | No public A13 Linux support. Modem firmware, RF calibration, and SIM/SEP dependencies are out of scope. |
| Internal audio, camera, sensors, haptics, NFC | No drivers. Stubs must report failure, not fake success. |
| GPU acceleration, native KMS display, hardware video decode | Needs new A13 display and GPU work. Not part of the first Android milestone. |
| Persistent unsigned boot, custom first-stage bootloader | iBoot still verifies its manifest. Replacing iBSS would also need DRAM training, PMU setup, and panel work for no gain. |
| Firmware or ROM redistribution | Apple firmware is user-supplied. Third-party blobs need a license review. |
| A security product or hardened OS | The research image is not trusted by the SEP and gets no security claims. |

## Entry rules

A device run may start only when all of these are true:

- The lab owns the device or has written permission to test it.
- The device holds no production data. Remove the SIM. Sign out of the Apple ID. Erase the device.
- The host and cables are labelled and known-good.
- The exact IPSW, iBSS, device tree, trust cache, and IM4M are locally available and hashed.
- The published entry tool is available under terms the project can accept.
- A stop rule exists for the run: thermal limit, time limit, reset limit, and a rule to stop on any sign of storage corruption.

If the entry tool is unavailable or its legal status is unclear, only M1 work continues. **Do not replace it with a new exploit effort.** That would change the project into a different, excluded project.

## Evidence labels

| Label | Meaning | Example |
|---|---|---|
| `PUBLIC` | A primary document, source tree, or project record that we read directly. | OrchardLinux A13 bring-up notes; Apple Platform Security. |
| `REPORTED` | A secondary report or a source that is unavailable now. | The original `usbliter8` write-up, which returned "unavailable". |
| `LOCAL` | We reproduced the result on our own lab hardware and kept the logs. | "10/10 cold boots to m1n1 on unit N104-01." |
| `UNVERIFIED` | An assumption that needs live device or lab verification, or a claim that is not yet checked. | "USB adb works on the A13 research image." |
| `NO-GO` | Excluded by scope. Do not spend time on it in this project. | SEP access; cellular; persistent unsigned boot. |

Only `LOCAL` results may be written without a qualifier. A `PUBLIC` or `REPORTED` result stays labelled as such, even if two projects agree.

## Key assumptions that must be tested live

Each item below is `UNVERIFIED` until the milestone gate logs a pass on our hardware:

- The lab device matches `N104` with CPID `0x8030` and BDID `0x04`.
- Our unit accepts the published `usbliter8` path with the selected RP2350 board and cable.
- A valid `iPhone12,1` IM4M with `rdtr`, `rtsc`, and `rkrn` is available for the chosen IPSW version.
- The public A13 kernel, m1n1, and device tree boot our unit to a console.
- A DCSD serial cable works on our unit, or framebuffer logging is enough for early failures.
- `simpledrm` exposes a usable DRM/framebuffer device for the planned Android software path.
- A 16K-compatible Android 16 GSI and the required graphics/allocator HAL pairing boot on the 16K kernel.
- The power, thermal, and charging behavior is safe for the planned test durations.

## Safety and legal position

- Modifying a device can void warranties. A failed write can erase the device or make it unable to boot. Keep a restore path and do not use a primary phone.
- Battery and charging faults can cause fire. Inspect the battery. Use a fire-safe surface. Do not leave a research device charging unattended or at 100% for days.
- Apple firmware is licensed material. The project does not redistribute it. Each operator extracts inputs from their own legally obtained device or IPSW.
- BootROM research tools can be subject to export controls and anti-circumvention law. The project does not give legal advice. Confirm local rules before M2.
- Logs can contain ECID, serial numbers, MAC addresses, and network details. Redact them before sharing. Never commit them to this repository.
- Third-party code and binaries keep their own licenses. An absent license means no reuse permission. Record this in the manifest before use.
