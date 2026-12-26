# 06 — Open questions and lab requirements

Every item in this document needs an answer or a live check before the gate that depends on it. Items marked `UNVERIFIED` are assumptions, not findings.

## Open questions

| ID | Question or assumption | Why it matters | How to resolve | Gate | Status |
|---|---|---|---|---|---|
| OQ-01 | Can `usbliter8` be obtained from an authentic source and used under acceptable terms? The original repository returned 404 and the original write-up returned "unavailable". Mirrors have no visible license file. | Without a lawful external entry, M2 cannot start. A replacement exploit is out of scope. | Record mirror commits, release UF2 hashes, and archived write-up. Get a license/provenance review. If unresolved, stay at M1. | M2 | `Resolved by owner decision 2026-12-26: personal use only, no redistribution, no vendoring; no legal clearance obtained; owner accepts the risk (D-001, D-002)` |
| OQ-02 | Do our devices match N104 with CPID `0x8030`, BDID `0x04`, 4 GB RAM, and 64/128 GB storage? | The public device tree, touch, and Wi-Fi details are board-specific. A different board is not a safe target. | Read DFU identity and device data on our units; record aliases and hashes, not serial numbers. | M1 | `UNVERIFIED` |
| OQ-03 | Are both units clean, unlocked, and free of production data? | SEP-protected data and Activation Lock must stay out of the project. | Erase, remove SIM, sign out of Apple ID, disable Find My, record restore path. | M0 | `UNVERIFIED` |
| OQ-04 | Which IPSW route should we use: 16.4 / 20E247, 18.6.2 / 22G100, or another? | Cascadia uses 16.4 iBSS with a one-instruction patch. Orchard uses 18.6.2 iBSS with an A12 anchor patcher. Mixing them is not a plan. | Pin both routes, compare extracted hashes and license notes, choose one, and record why. | M1, M2 | `Decided (D-003): Orchard 18.6.2 primary, Cascadia 16.4 fallback` |
| OQ-05 | Do we have a real `iPhone12,1` IM4M with `rdtr`, `rtsc`, and `rkrn` for the chosen version? | iBoot still verifies its manifest. A missing ticket blocks the chain. | Extract from the operator's saved SHSH blob for any iPhone12,1. Check tags with `ipsw`. Never generate or edit a ticket. | M1 | `UNVERIFIED (research 2026-12-26: standard Image4 extraction from a saved .shsh/.shsh2 via img4tool/ipsw; rkrn/rdtr/rtsc tags common; full A13 N104 tag list and live generation UNVERIFIED)` |
| OQ-06 | Does a DCSD serial cable work with iPhone 11 at 115200 8N1? | Early m1n1 and kernel failures are hard to diagnose without logs. | Test with the lab unit. If it fails, use `earlycon=applefb` plus USB serial after handoff and accept blind early failures. | M1, M2 | `UNVERIFIED (research 2026-12-26: 115200 baud confirmed on other Cascadia platforms; A13 N104 8N1 framing, pinout, and adapter need UNVERIFIED)` |
| OQ-07 | Which RP2350 board and cable are reliable on our desk? The tool docs say RP2040 does not work on A13 and warn that code changes can break timing. | Entry is racy; a marginal cable or board causes false failures. | Use a tested board from the public list, a short Lightning-to-USB-A cable, and no USB-C cable. Label and record each board. | M2 | `UNVERIFIED (research 2026-12-26: four tested RP2350 boards documented; Waveshare RP2350 USB-A recommended; failure modes documented (USB-C/long cables, broken-LLB DFU, QSPI timing); no reliability benchmark; desk reliability UNVERIFIED)` |
| OQ-08 | Does DWC3 device mode give a stable serial shell and later `adbd`? Does USB recover after a suspend or a host disconnect? | USB is the main control and data path. Orchard reports USB does not re-enumerate after s2idle. | Test ACM serial, CDC-ECM, and host reconnect in M3A. Test functionfs/`adbd` in M4B. Use a gadget watchdog. Do not use s2idle in gates. | M3A, M4B | `UNVERIFIED (research 2026-12-26: USB networking and SSH work on iPhone 11 Linux 7.2; OrchardLinux discovers devices over USB; A13/T8030 DWC3 role-switch/VBUS/OTG quirks UNVERIFIED)` |
| OQ-09 | What kernel config is required beyond 16K pages and no PAC/BTI? | Android needs binder, memfd, dma-buf, and other features. The public A13 desktop kernel was not built for Android. | Start from the pinned A13 config. Add one feature at a time. Record each option and its reason. | M3A, M4B | `UNVERIFIED (pinned defconfig is the baseline; Android 16 GSI is 16K-aligned; research 2026-12-26: AOSP android-base.config (android-6.12) defines required options; memfd replaces ashmem, CONFIG_DMABUF_HEAPS replaces ion; full delta beyond pinned defconfig UNVERIFIED)` |
| OQ-10 | What can `simpledrm` actually do on N104: dumb buffers, atomic commit, page flip, fbdev, blank/unblank? What are the real stride and color order? | The Android graphics path depends on these limits. A CPU presenter is feasible only if the kernel side exposes a usable surface. | Probe in M4A. Read DRM ioctls, `modetest`, and fbdev geometry. Record the decision. | M4A | `UNVERIFIED (research 2026-12-26: simpledrm drives firmware-provided framebuffers since Linux 5.14; N104 framebuffer size/format/rotation and SurfaceFlinger gaps (vsync, planes) UNVERIFIED)` |
| OQ-11 | Which touch panel personality and firmware does each unit have? Does touch use polling or interrupts? | A wrong firmware or calibration gives unusable input. Cascadia reports panel personality `C1FC2,2`; other panels may differ. | Read the personality on each unit, extract the matching firmware from the operator's image, calibrate per device, and log raw events. | M3B | `UNVERIFIED (research 2026-12-26: multi-touch works on N104 Linux 7.2 via Sandcastle Z2 driver; n104 IPSWs include Multitouch FUD component; IC part number, DT node, runtime firmware/personality UNVERIFIED)` |
| OQ-12 | Is the NVMe write gate reliable enough for a RAM-only baseline? Can Android be prevented from writing to raw disk by mistake? | Losing iOS or calibration data is unacceptable. Android normally wants writable `/data`. | Use tmpfs `/data` and no disk root. Treat NVMe as read-only. Audit mounts and udev/init rules. Test write attempts in a controlled M3 run only after the gate is reviewed. | M3A, M4B | `UNVERIFIED (research 2026-12-26: internal storage works as Linux disk on iPhone 11 Linux 7.2 (erases iOS); OrchardLinux A13 read-only/write-gate/power-management UNVERIFIED)` |
| OQ-13 | Which Android 16-generation GSI boots on a 16K kernel, and what must be rebuilt? | A 4K-only GSI will fail at ART/zygote. iDroidik reports that 4K GSIs cannot run and that 16K-aligned Android 15/16 GSIs are needed. | Pick a pinned page-size-agnostic GSI. Audit ELF alignment and 64-bit-only use. Rebuild added vendor code with 16K alignment. | M4B | `Resolved 2026-12-26: pinned Android 16 GSI BP2A.250605.031.A3 has all 64-bit ELF p_align >= 16 KiB; compatible with a 16K kernel` |
| OQ-14 | Which composer/allocator pair fits the pinned GSI and `simpledrm`: `drm_hwcomposer` + `minigbm`, or a small fbdev presenter + CPU allocator? | SurfaceFlinger needs a working HWC and gralloc. ABI versions differ between Android releases. | Use M4A evidence. Build the smallest pair that matches the GSI ABI. Record every service interface version. | M4A, M4B | `UNVERIFIED (research 2026-12-26: drm_hwcomposer (HWC2/HWC3) + minigbm is the standard mainline pair; drmfb-composer (HWC2.1) is a simpler fallback; fit with pinned GSI and simpledrm UNVERIFIED)` |
| OQ-15 | Does SwANGLE run well enough for a launcher on 4 GB RAM and an A13 CPU at fixed clocks? | CPU rendering is the main cost and thermal risk. Boot loops may come from memory pressure or shader-cache work. | Build a minimal Android target, use SKIA GL if the Vulkan backend shows sync glitches (a public software-rendering note), disable shader pre-runs, and measure boot time, memory, and frame time. | M4B | `UNVERIFIED (research 2026-12-26: SwANGLE/LLVMpipe FPS on A13 UNVERIFIED; no A13 benchmarks found)` |
| OQ-16 | Are Wi-Fi and Bluetooth required for M4, and is per-device calibration handled safely? | Android networking may depend on a Wi-Fi HAL, but the gate can use USB adb. Firmware is not redistributable. | Keep Wi-Fi/BT optional for M3B and M4. If used, extract firmware and calibration locally, and keep an isolated network. | M3B, M4B | `Resolved: kept optional for M3B/M4; firmware and calibration stay local-only` |
| OQ-17 | What are safe thermal, charging, and runtime limits for Android on this phone? Public work runs fixed clocks, warns about overheating at 100%, and reports suspend/USB issues. | This is a battery safety issue, not only a stability issue. | Before M2, write thresholds (working estimate: stop at 45 °C battery). Log temperature and charge each run. Keep charging supervised. Reassess with lab owner. | M0–M4 | `UNVERIFIED (working estimate 45 °C set in D-001; lab confirmation still needed)` |
| OQ-18 | What legal and license constraints apply to Apple firmware extraction, the entry tool, AOSP/GSI, and any reused drivers? | The project cannot publish or ship what it cannot license. | Record licenses for every upstream. Do not commit Apple files. Check local law for the entry tool. Use counsel if needed. | M0 | `Resolved by owner decision 2026-12-26: personal research use only; no redistribution or shipping; Apple files stay local and uncommitted; GSI and drivers used under their own licenses; owner accepts the risk (D-001)` |
| OQ-19 | Does any public A13 Android/GSI port exist now? | The plan assumes none was found on 2026-12-26. If one appears, it may replace part of M4. | Repeat the search before M4. Evaluate the new work as a baseline; do not assume compatibility. | M4 | `Resolved 2026-12-26: no public Android-on-A13 port found; Scion runs iOS on Android (opposite direction)` |
| OQ-20 | What build differences are acceptable for AOSP/GSI? | Bit-for-bit claims need a clear allow-list. | Pin the build image and repo manifest. Compare two clean builds. List allowed differences with reasons. | M1, M4B | `UNVERIFIED (docs/05 only defines the process and generic examples; research 2026-12-26: AOSP android-base.config required options, memfd/ashmem and dmabuf/ion notes; no AOSP/GSI-specific allow-list exists yet)` |

## Hardware and lab requirements

### Devices and entry tooling

| Item | Quantity | Purpose | Notes |
|---|---|---|---|
| iPhone 11, `iPhone12,1` / N104 | 2 (primary + spare) | Research target and recovery comparison | `UNVERIFIED` condition; inspect battery; 64 GB or 128 GB; no SIM or personal data. Do not substitute an 11 Pro or 11 Pro Max. |
| RP2350 board (tested type, for example Pico 2 or Waveshare RP2350 USB-A) | 2 + 1 spare | Runs the external DFU entry tool | A13 does not work on RP2040. Label each board and record its firmware hash. |
| Short Lightning-to-USB-A cable | 4 | Entry and host links | Do not use USB-C cables for the entry tool; pinout differs. Label all cables. |
| DCSD serial cable (optional but recommended) | 1 | Early boot log at 115200 8N1 | Compatibility with our unit is `UNVERIFIED`. If absent, rely on framebuffer early logs and USB serial. |
| Known-good Lightning cables for normal host/DFU | 2 | Recovery and stock checks | Keep separate from entry cables. |

### Host and build equipment

| Item | Minimum or target | Purpose | Notes |
|---|---|---|---|
| Primary build host | Linux x86_64, 32 GB RAM, 300 GB free disk for AOSP | Kernel, m1n1, GSI, and image builds | Docker or Podman. The exact CPU/RAM needs are `UNVERIFIED`; 300 GB is a planning figure. |
| Check host | macOS arm64 or second Linux host | Independent build/extraction check | Optional; useful for two-build comparison. |
| USB ports / powered hub with switches | 1 powered hub + 2 spares | DFU, serial, RP2350, recovery | Label ports. Do not rely on an unpowered hub for DFU. |
| USB power meter, inline | 1 | Measure charging and rough power draw | Accuracy is `UNVERIFIED`; use for trend and safety, not calibrated claims. |
| Thermal probe or thermal camera | 1 | Check phone and battery temperature | Working stop limit: 45 °C, confirm before M2. The SMC battery data is a second check. |
| Fire-safe charging surface and nearby smoke detector | 1 | Battery safety | Do not charge unattended. Do not leave at 100% on cable for days. |
| ESD mat and wrist strap | 1 | Handle boards and phones safely | Not a substitute for power safety. |
| Isolated Wi-Fi access point | 1 | Wi-Fi tests without the lab's main network | WPA2, no production credentials, no route to private devices. |
| Off-device backup storage | ≥ 64 GB | Save redacted logs, hashes, evidence | Keep unredacted logs offline. |

### Software prerequisites (host)

| Tool | Purpose | Notes |
|---|---|---|
| Python 3.9 or newer, git, bash | Run checks and version control | Core requirements for `scripts/verify.sh`. |
| Docker or Podman | Kernel and AOSP build containers | Linux host preferred. Record image digest. |
| `ipsw` | Extract and inspect IPSW/IMG4 inputs | Public A13 recipes reference 3.1.714. Pin the version. |
| `dtc`, device-tree compiler | Device tree inspection and builds | Record version. |
| `libirecovery` / `irecovery`, `pyusb` | DFU/recovery and entry-tool communication | Version matters less than a recorded one; USB permissions are a common failure. |
| Clang, lld, Rust, Cargo, CMake, Ninja | m1n1 and kernel builds | Use pinned versions; do not rely on the distro default without recording it. |
| `picotool` and Pico SDK 2.2.0 | Flash or rebuild RP2350 firmware | Only build the entry tool from source after license review. |
| AOSP build dependencies | GSI and vendor image builds | Install from the pinned Android source instructions. Keep a clean build container. |

The host does not need JTAG, a SEP probe, a SIM, RF test equipment, or a camera fixture. Those are outside scope.

## Lab setup checklist

- [ ] Two N104 devices registered by alias. No serial numbers or ECIDs in shared records.
- [ ] Devices erased, SIM removed, Apple ID signed out, Find My off, restore path tested.
- [ ] Battery inspected. Any swelling removes the device from service.
- [ ] Lab bench is clear, non-flammable, and supervised during charging.
- [ ] Cables and RP2350 boards labelled. Entry cable is short and Lightning-to-USB-A.
- [ ] Isolated Wi-Fi AP ready. No production accounts or credentials on the devices.
- [ ] Power meter or thermal probe ready. Stop limit written down.
- [ ] Host doctor output saved. Input manifest and run record template ready.
- [ ] Restore computer and cable available before the first M2 run.
- [ ] Owner knows the stop rules and the rule to stop at M1 if the entry tool is unavailable or unlicensed.

## Assumption register summary

All items below are `UNVERIFIED` until a lab record shows a pass:

- Device identity and condition (OQ-02, OQ-03).
- Entry tool availability, authenticity, and license (OQ-01).
- IPSW, iBSS, and IM4M availability (OQ-04, OQ-05).
- Serial and entry-hardware reliability (OQ-06, OQ-07).
- Boot chain reproducibility on our units (OQ-04 through OQ-08; M2 gate).
- 16K kernel and Android config (OQ-09, OQ-13).
- Display, touch, and input behavior (OQ-10, OQ-11).
- Storage write protection (OQ-12).
- Graphics stack and SwANGLE behavior (OQ-14, OQ-15).
- Wi-Fi/BT need and calibration (OQ-16).
- Thermal, charging, and runtime safety (OQ-17).
- Legal and license position (OQ-18).
- Public A13 Android existence at M4 time (OQ-19).
- Build reproducibility allow-list (OQ-20).
