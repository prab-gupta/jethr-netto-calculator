# 02 — Adjacent precedents: what transfers to A13

This document uses earlier projects as architecture references only. It does not copy their exploit paths or hardware code.

## Summary

| Project | Platform and entry | Public result | What transfers to iPhone 11 / A13 | What breaks or does not transfer |
|---|---|---|---|---|
| **checkm8 + pongoOS** | A5–A11 through a USB DFU BootROM flaw; pongoOS is a pre-boot environment | Tethered RAM boot chain used by checkra1n and palera1n; used by Sandcastle, iDroidik, x-droid | DFU workflow; RAM-only boot; staged payloads; serial console conventions; device-tree fixups; keeping signed iOS intact | **The entry does not exist on A13.** Do not use checkm8, pongoOS loaders, or their addresses. The A13 baseline goes through iBSS and m1n1 instead. |
| **m1n1** (Asahi, Hoolock "idevice", Orchard) | Bare-metal Apple Silicon loader | CPU start, chicken bits, USB PHY, PCIe setup, device-tree fixups, handoff to Linux | Direct reuse. Orchard's m1n1 starts A13 cores and sets up A13 USB PHY and PCIe in public reports. | M1-specific init and device trees do not apply. Pin the A13-capable upstream branch and verify every offset on our board. |
| **Project Sandcastle** | iPhone 7 / 7+ / iPod touch 7 (A10) with checkm8 → pongoOS → Linux → Android 10 GSI | Linux and Android 10 on A10 with CPU, UART, USB, display, storage, touch, Wi-Fi, and PMU. No GPU, audio, camera, or cellular. | Architecture: Linux kernel plus GSI, syscfg and firmware extraction, touch daemon, partial-hardware userland, software rendering fallback, HAL stubs, RAM root as the safe baseline | checkm8 and pongoOS loaders; A10 kernel and drivers; A10 device tree; old Android 10 package layout. A13 needs its own display, USB, PCIe, Wi-Fi, and power path. |
| **iPhone 7 Android 16 builds (iDroidik)** | iPhone 7 (A10) with palera1n/checkm8, two PongoOS stages, Sandcastle Linux 5.4, Android 16 GSI | Android 16 booted to a desktop; touch, Wi-Fi, software rendering through ANGLE + SwiftShader; persistent `/data`; HAL stubs | Software rendering stack (ANGLE over SwiftShader's Vulkan); using an Android 16, page-size-agnostic GSI; 16K ELF alignment; persistent-data patterns; fail-closed audio HAL stubs | PongoOS chainloaders and their commands; A10 kernel config and offsets; the 4 GB `nand` image layout; A10 touch and Wi-Fi drivers. Do not copy its boot scripts to A13. |
| **x-droid** | iPhone X (A11) with checkm8 → pongoOS → m1n1 → Linux → LineageOS 23.2 | Android 16 boots to the launcher; custom A11 display and GPU stack; Wi-Fi, Bluetooth kernel side, touch; no audio, camera, cellular; high idle drain. | m1n1 handoff; 16K page kernel; GSI build and packaging; staged display then GPU approach; HAL strategy; documented limits | checkm8 and pongoOS; A11 G10 GPU and display code; A11 device trees. A13 has a different GPU family and no A13 display driver in this plan. |
| **Project Cascadia A13** | iPhone 11 (`N104`) with external `usbliter8` → patched iBSS → m1n1 → Linux 7.2 | Alpine/XFCE desktop on the framebuffer; all six cores, touch, USB serial/network, Wi-Fi, Bluetooth, NVMe write gate; RAM/NFS/disk roots; no native display, GPU, audio, or stable cpufreq | **The closest baseline.** Direct lab recipe: inputs, IM4M requirement, bootargs, framebuffer, touch, USB, Wi-Fi, power quirks, and failure messages | No Android/GSI. Alpine and XFCE are not an Android userspace. Its display work is a framebuffer console, not a composer. |
| **OrchardLinux A13** | iPhone 11 (`N104`) with external `usbliter8` and iOS 18.6.2 iBSS patched by an A12 anchor patcher; m1n1; Linux 7.3-rc1 | `hardware-check` boot on N104: `simpledrm`, touch, SMC buttons, battery, USB, Wi-Fi, Bluetooth, read-only NVMe; later backlight and screen-off reports. Other A13 boards not started at the time of the record. | Latest A13 kernel/driver baseline; firmware recipes; A13 device data; SMC and DWI backlight work; an alternative iBSS version to compare with Cascadia's 16.4 route | No Android/GSI. Other A13 boards not validated. It assumes the same external entry tool. Treat its claims as public reports until reproduced here. |
| **`usbliter8`** | A12/A13/S4/S5 BootROM entry with physical DFU access and RP2350 | Runs code in DFU; `PWND` serial marker; enables loading a patched boot chain; SEP not compromised; tethered | The only public entry to plan around. It is an external tool, not a bootloader. | Original source and write-up unavailable when checked; mirrors exist; no license file visible. RP2040 fails on A13. It does not give persistent boot or SEP access. |

The "iphone-android on A11" reference in the brief was matched to **x-droid** in the sources checked. No separate project with that exact name was found.

## Precedent notes

### checkm8 and pongoOS are architecture references only

checkm8 is a USB DFU BootROM flaw in A5 through A11 devices. Later SoCs changed the code path that it needs. A13 is outside its range.

pongoOS is useful as a design reference: a small pre-boot environment that loads payloads into RAM, fixes up the device tree, and jumps to a kernel. It is not a drop-in stage for A13. Public A13 work keeps Apple's iBSS and starts its own code at m1n1.

### Sandcastle shows the shape of the Android problem

Sandcastle proved that a Linux kernel plus a GSI can be a practical way to bring Android to Apple hardware without a complete vendor Android tree. It also showed the limits: no GPU, audio, camera, or cellular.

iDroidik later showed that software rendering through ANGLE and SwiftShader can carry an Android 16 desktop on the same class of kernel. That software path is the one this plan adopts for M4. Its two-stage pongoOS loader is not transferable.

### A13 adds new hardware work, not only a new entry

The main differences from A10 and A11 are:

- **Entry:** no checkm8. Use the external `usbliter8` route or stop.
- **Boot handoff:** iBSS and m1n1, not pongoOS loaders.
- **Memory protection:** a 16K-page Linux kernel with PAC/BTI disabled. The 4K GSI binaries cannot simply run; all native code must be 16K compatible.
- **Display:** `simpledrm` only. No native display driver. Android needs a CPU presenter and allocator before any composer acceleration.
- **GPU:** no driver. SwANGLE (ANGLE over SwiftShader Vulkan) is the rendering path.
- **Power:** no stable DVFS, suspend issues, and charging warnings. The research image is not a phone replacement.

### x-droid is an upper-bound reference

x-droid is a strong public example of the final Android shape on a checkm8-capable iPhone. It has a custom display and GPU stack that took substantial reverse engineering. Use it to understand layering, build outputs, and HAL boundaries. Do not import A11 GPU code or assume A13 will follow the same schedule.

## What the project should reuse

Reuse, with pins and licenses:

- m1n1 A13 support from the pinned upstream.
- A13 Linux kernel and device tree from the pinned upstream person or project.
- Public A13 boot-route recipes: pinned iBSS, IM4M handling, bootargs, and touch/Wi-Fi firmware extraction.
- Android 16 GSI as a page-size-agnostic base.
- Existing ANGLE/SwiftShader (SwANGLE) stack and graphics allocator/composer patterns from software-rendering bring-up work.
- Existing HAL stub patterns that report `UNSUPPORTED` instead of faking hardware.

Do not reuse:

- checkm8 or pongoOS shellcode, offsets, or loaders.
- `usbliter8` code inside this repository.
- Apple firmware, SHSH/IM4M tickets, calibration data, or device trees extracted from hardware.
- A10 or A11 display/GPU/touch code as if it were A13 code.
- x-droid or Sandcastle images as a base without checking licenses and compatibility.

## Implication for the milestone plan

The project is **integration and Android enablement** on top of an A13 Linux baseline, not a from-scratch bootloader project. If the public baseline fails to reproduce on our unit, the correct response is diagnosis and, if needed, a stop at M2. Writing a new entry or a new first-stage loader is outside scope.
