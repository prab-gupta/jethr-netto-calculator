# 01 — Architecture and lock/threat boundaries

## 1. Target stack

The planned stack reuses the published A13 Linux path and adds an Android software-rendering layer. It does not replace the first-stage bootloader.

```text
HOST (Linux or macOS)                              iPHONE 11 / N104 / A13
┌──────────────────────────────┐                  ┌─────────────────────────────────────┐
│ pinned IPSW inputs           │                  │ BootROM (SecureROM)                 │
│  iBSS, DeviceTree, trustcache│                  │  ├─ normal boot: verifies iBoot     │
│  IM4M from user SHSH         │                  │  └─ DFU: external usbliter8 entry   │
│  m1n1, Linux, initramfs, GSI │                  │              │ (RAM, tethered)     │
│                              │   USB / DFU      │              ▼                      │
│ checks, hashes, logs, pins   │◄────────────────►│ iBSS / iBoot stage (Apple-derived)  │
│                              │   USB gadget     │  └─ manifest + image checks         │
└──────────────────────────────┘                  │              │                      │
                                                  │              ▼                      │
                                                  │ m1n1 (loader / handoff)             │
                                                  │  ├─ CPU start, chicken bits         │
                                                  │  ├─ USB PHY, PCIe, DT fixups         │
                                                  │  └─ jump to Linux                    │
                                                  │              │                      │
                                                  │              ▼                      │
                                                  │ Linux, 16K pages, no PAC/BTI        │
                                                  │  ├─ serial, framebuffer, input      │
                                                  │  ├─ USB gadget, NVMe (read-only)     │
                                                  │  └─ Wi-Fi / Bluetooth (optional)     │
                                                  │              │                      │
                                                  │              ▼                      │
                                                  │ AOSP/GSI + SwANGLE + HAL stubs      │
                                                  │                                      │
                                                  │ SEP: separate signed boot, NOT used  │
                                                  └─────────────────────────────────────┘
```

The chain is tethered. Removing power ends the research session. A normal power-on returns to the signed Apple boot path.

## 2. Published A13 handoff (baseline, not yet reproduced here)

| Stage | What public A13 work uses | Status | Notes |
|---|---|---|---|
| 1. DFU entry | USB DFU plus an RP2350 board running `usbliter8` | `PUBLIC` / `UNVERIFIED` locally | RP2040 does not work on A13. Original repository is unavailable; mirrors exist. |
| 2. Boot chain in RAM | Apple iBSS from a pinned IPSW, patched for the board | `PUBLIC` / `UNVERIFIED` locally | The iBSS still requires a real Apple-signed IM4M. Apple's iBSS stays in the chain. |
| 3. Handoff | m1n1, loaded as the restore kernelcache, starts the A13 cores and jumps to Linux | `PUBLIC` / `UNVERIFIED` locally | Project Cascadia explicitly avoids a home-made bootloader: m1n1 starts after iBSS. |
| 4. Kernel | Linux with 16K pages, no PAC/BTI, Apple A13 device tree | `PUBLIC` / `UNVERIFIED` locally | Orchard reports Linux 7.3-rc1; Cascadia reports Linux 7.2. Pin one tree. |
| 5. Root | initramfs, NFS root, or Linux-owned storage | `PUBLIC` / `UNVERIFIED` locally | RAM boot leaves iOS alone. Giving the disk to Linux erases iOS; that is not the baseline. |
| 6. Android | AOSP/GSI, CPU rendering, HAL stubs | Planned | No public A13 Android/GSI was found. This is the project's addition. |

Do not add a new stage-0 loader in front of m1n1. The hard parts that iBSS and m1n1 already handle are DRAM training, PMU voltages, cluster start, and early display state. Replacing them adds risk without helping the Android goal.

## 3. Lock and threat boundary matrix

This matrix separates what the public entry can cross from what stays locked. "Use" means what the research image may rely on. "Boundary" means what the image must not cross.

| # | Block | Lock, verifier, or trust anchor | Public A13 evidence (2026-12-26) | What the research image may use | Boundary that remains | Status |
|---|---|---|---|---|---|---|
| 1 | **BootROM / SecureROM** | Immutable BootROM; Apple Root CA public key verifies iBoot; on A12 and later, DFU sets the Boot Progress Register | checkm8 stops at A11. `usbliter8` gives tethered A12/A13 code execution in DFU with an RP2350 board, physical access, and a Lightning connection. The original source is unavailable; mirrors exist. | Load a RAM chain from DFU. A `PWND` marker shows the entry succeeded. | No persistent change. Power cycle returns to the normal signed boot. This is a physical, tethered entry, not a jailbreak of the SEP. Tool availability and license are fragile. | Entry `UNVERIFIED` locally |
| 2 | **iBoot / Image4** | Apple-signed manifest (IM4M) binds board, components, and nonce. iBoot verifies the next stage, device tree, trust cache, kernelcache, and ramdisk. | Public A13 boot uses a patched iBSS and a real `iPhone12,1` IM4M from a saved SHSH blob, with `rdtr`, `rtsc`, and `rkrn` entries (`rdsk` if a ramdisk is used). An invalid ticket gives "Device Tree image not valid". iBoot rejects an oversized kernel image. | Pass m1n1 and Linux to iBoot as the restore payload, using a user-supplied real manifest and the exact pinned IPSW. | No forged manifest. No unsigned persistent boot or install to the boot chain. Apple-signed inputs stay local and unredistributed. A saved SHSH for the target version is required. | Manifest availability `UNVERIFIED` locally |
| 3 | **SEP / Secure Enclave** | Separate core; SEPROM verifies sepOS; A13 Boot Monitor and SCIP guard executable pages; encrypted, authenticated memory; UID/GID; OS-bound keys | Apple documents the A13 Boot Monitor and SCIP. `usbliter8` does not compromise the SEP. Linux does not get SEP services. | Nothing. Treat the SEP as an unavailable coprocessor. Measure only whether its absence blocks boot. | No access to iOS Data Protection keys, passcode data, Face ID, Apple Pay, or OS-bound keys. SEP-dependent services fail. Work on the SEP is `NO-GO`. | Permanent `NO-GO` |
| 4 | **PAC / APRR / PPL** (the request's "PAC/PPR") | Pointer Authentication Codes sign pointers with secret keys; APRR controls page permissions; PPL protects page tables and signed code in XNU | Apple documents PAC and PPL on A13. The public A13 Linux kernel uses 16K pages and runs without PAC/BTI. | Run a separate Linux kernel built for the A13 path. The loader must respect cache, TLB, memory reservations, and 16K pages. | This is not a break of XNU PPL. The research image does not modify iOS kernel pages. Exact PAC/BTI and cache settings must be copied from the pinned upstream and then tested. | Configuration `UNVERIFIED` locally |
| 5 | **Display / DCP / GPU** | Apple display pipeline, display coprocessor (DCP), panel, backlight, and AGX GPU; no open A13 driver | A13 Linux uses `simpledrm` on iBoot's framebuffer (`828 × 1792`) and reports DWI backlight control. Native KMS display and GPU acceleration are missing. | `simpledrm` for the console and CPU composition. Read the framebuffer. Use only the tested backlight path. | No hardware composer acceleration, no GPU, no camera path, no native page-flip driver. The DCP role and panel power sequence are not characterized here. | Live panel test `UNVERIFIED` |
| 6 | **USB** | DWC3 controller, ATC PHY, DART; BootROM exposes DFU; Linux uses DWC3 device mode | A13 Linux brings up DWC3 device mode: ACM serial and CDC-ECM network. USB host mode is missing. After suspend, Orchard reports USB does not re-enumerate. The DFU path is the entry surface. | DFU entry through the RP2350; post-boot serial, network, SSH, and later adb over USB. | No USB host. No guarantee after s2idle. A USB gadget watchdog is needed. Exploit timing errors are a normal failure mode, not a bug to fix in Linux. | Gadget/adb on our unit `UNVERIFIED` |
| 7 | **PCIe** | Apple PCIe root complex, DART address translation, SMC/PMGR power domains and clocks | A13 Linux brings up PCIe and uses port 2 for the BCM4378 Wi-Fi/Bluetooth module. L1 ASPM must stay off or Wi-Fi stalls. DART faults are fatal. | Wi-Fi and Bluetooth through the pinned `brcmfmac`/`hci_bcm4377` path. | No general-purpose PCIe use. Do not probe unknown endpoints. The baseband is not a supported target. Wrong power or DART setup can panic the kernel. | Bring-up `UNVERIFIED` locally |
| 8 | **Baseband / cellular** | Separate modem processor with signed firmware; SIM and carrier calibration; likely a PCIe endpoint | A13 Linux marks cellular as missing. The A11 Android project also has no cellular. No public A13 cellular work was found. | Nothing. Do not initialize the modem. | No calls, SMS, mobile data, or emergency calls. Do not treat emergency service as available. Modem and SIM work are `NO-GO`. | Permanent `NO-GO` |
| 9 | **Wi-Fi / Bluetooth** | Broadcom BCM4378 on PCIe; firmware, CLM, TxCap, and per-device NVRAM/calibration; SMC power rails | Orchard and Cascadia report Wi-Fi scan/connect and Bluetooth input/audio after loading firmware from the operator's own iOS 17.7 image. Calibration comes from the phone's syscfg. | Networking over Wi-Fi and optional Bluetooth input/audio. Extract firmware locally from the operator's own files. | Do not redistribute firmware or calibration. Do not assume one calibration fits all units. No monitor-mode or custom-firmware claims. Depends on PCIe and SMC power. | On our unit `UNVERIFIED` |
| 10 | **Audio** | Internal codec, audio DSP, speaker protection, microphones; Bluetooth audio is a separate path | A13 Linux has no internal speaker or microphone driver. Bluetooth audio works through the BCM4378. The exact internal codec model is not verified here. | Optional Bluetooth audio only, after Wi-Fi/BT works. All internal audio HAL calls return `UNSUPPORTED`. | No speaker, microphone, or voice-call audio. Do not report a fake working microphone. The audio DSP and codec setup are unknown. | Codec details `UNVERIFIED`; stub is `NO-GO` work |
| 11 | **Power / PMU / SMC** | SMC and PMU firmware, RTKit, charger, battery, rails, thermal limits, DVFS | A13 Linux reads battery and charger data, handles buttons, and powers Wi-Fi/backlight through the SMC. CPU frequency scaling is disabled because of hangs. Suspend and USB recovery have open issues. At 100% on cable, charging stops with an overcharge warning. | SMC poweroff/reboot, battery and temperature telemetry, supervised charging. Run at fixed clocks. | No stable DVFS or suspend. Android power draw and thermal limits are unknown. The device is not safe as a daily phone. Stop on temperature, swelling, or charging faults. | Android power safety `UNVERIFIED` |
| 12 | **Storage / NVMe** (added because it protects the device) | Apple ANS2 NVMe, DART, partition layout, keybags; iOS FileVault | A13 Linux reads NVMe read-only in the public hardware check. Cascadia uses a write gate so only a Linux-owned namespace is writable. Giving the disk to Linux erases iOS. | RAM root by default. Read-only mounted NVMe for inspection. Persistent storage only on an explicitly dedicated, backed-up namespace, as a separate opt-in test. | No writes to Apple firmware, settings, calibration, or syscfg. No Android `/data` on raw disk in the baseline. A failed write can remove the restore path and iOS. | Write gate and Android storage `UNVERIFIED` |

## 4. Verified prerequisites and unverified entry points

### Verified in public sources

- The normal A13 boot chain is rooted in immutable BootROM and Apple-signed Image4 manifests. SEP and AP boot are separate chains.
- checkm8 does not apply to A13.
- A public tethered physical entry exists for A12/A13 (`usbliter8`). It does not break the SEP and does not make unsigned boot persistent.
- A13 Linux is public through at least two projects. It reaches a framebuffer console, USB, touch, Wi-Fi, Bluetooth, and read-only NVMe using `simpledrm` and CPU-side paths.

### Still unverified for this project

- The exact lab device, board, DFU IDs, IPSW, iBSS, IM4M, and tool versions.
- Reproducibility of the public boot chain on our hardware and with our host.
- USB gadget adb, `simpledrm` DRM behavior, touch on our panel, and Android 16K-page userspace.
- Power, thermal, and charging safety for Android workloads.
- Tool license and long-term availability.

### Hypothetical or nonexistent, and excluded

- checkm8 on A13.
- Untethered or persistent unsigned boot on A13.
- A forged IM4M or a bypass of Apple's manifest checks.
- SEP compromise or SEP-protected user-data access.
- A new bootloader that replaces iBSS without redoing DRAM/PMU/panel bring-up.
- Hardware GPU acceleration on A13 in this plan.
- Cellular, camera, internal audio, or a daily-driver power profile.

## 5. Threat model in one page

**Assets protected by Apple:** iOS user data and keys, the SEP, OS integrity, Activation Lock state, and the baseband. The research image gets none of these. It runs as an untrusted alternative OS in RAM.

**Assets protected by this project:** the lab device, iOS installation, calibration data, other devices on the network, and the integrity of build inputs.

**Main risks:**

| Risk | Effect | Control |
|---|---|---|
| Wrong device or wrong IPSW | Boot failure, wasted lab time, possible recovery mode | Check board IDs and hashes before each run. Keep one device as a spare. |
| Stale or missing IM4M | iBoot rejects the device tree or payload | Treat the IM4M as a per-run input; hash it; stop when it is missing. |
| Racy entry tool | Random failed entries, wedged USB, forced recovery | Count attempts; use known-good boards and short cables; use a hard stop rule. |
| Storage writes | Loss of iOS, calibration, or restore path | RAM-only baseline; read-only NVMe; no Android data on raw disk until a separate write milestone. |
| Power or thermal fault | Battery damage, shutdown, fire risk | Supervised charging, power meter, temperature checks, fixed clocks, stop thresholds. |
| Network exposure | Device open to an untrusted LAN | Isolated WLAN, no personal accounts, no production credentials; change default SSH keys. |
| Untrusted firmware or blobs | Supply-chain compromise | Hash and manifest every external input; no commits of proprietary blobs; pin upstream commits. |
| Tool license or source loss | Project cannot continue or cannot share results | Use an external tool; record provenance and license; do not vendor; prepare to stop at M1. |

The research image is not a security product. It is an experimental OS image on owned hardware. Do not use it for private data.
