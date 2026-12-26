# 08 — iPhone 11 (A13 N104) Android 16 porting research report

Research date: 2026-12-26. This document saves the research report supplied for the remaining open questions. Public project claims are self-reported unless a lab record here says `LOCAL`.

> Note: this document keeps the supplied report text. List bodies that were not present in the supplied text are marked as missing. Sources are also listed in `docs/references.md`.

## Summary

Public documentation confirms a viable tethered boot path for the iPhone 11 (iPhone12,1 / n104ap, Apple A13 T8030) into Linux via usbliter8 and a device-specific IM4M, with six CPU cores, multi-touch, Wi-Fi, Bluetooth, USB networking/SSH, and internal storage reported working on Linux 7.2 in Project Cascadia. However, most low-level details required for your specific stack—OrchardLinux (Linux 7.4.0, 16 KiB pages) hosting an Android 16 GSI (BP2A.250605.031.A3)—are UNVERIFIED in public excerpts, including N104's complete IM4M tag list, DCSD pinout and 8N1 framing, A13 DWC3 gadget quirks, the N104 touch controller IC and runtime firmware loading sequence, OrchardLinux A13 NVMe read-only/write-gate behavior, A13 SwANGLE performance, and the exact kernel config delta beyond OrchardLinux's pinned defconfig. [1][2]

The matrix below summarizes each of your nine questions, the best publicly supported answer, its sources, and a calibrated confidence rating (high, medium, low, or unverified). Detailed notes and caveats follow.

## Summary matrix

| Question | Short Answer | Source | Confidence |
|---|---|---|---|
| 1. IM4M for A13 N104 | Image4 boot tooling commonly uses rkrn, rdtr, and rtsc tags, and an IM4M is extracted from a saved .shsh/.shsh2 blob (img4tool/ipsw). iPhone 11 requires a real IM4M for that device, but the full A13 N104 tag list, live generation details, and any iDroidik A13 notes are UNVERIFIED. | Project Cascadia / ipadlinux.org, Legacy-iOS-Kit, ipsw docs, checkm8 Image4 guides | low |
| 2. DCSD serial cable | Apple S5L UART debug consoles run at 115200 baud on other Project Cascadia platforms, and Lightning's Tristar/Hydra chip exposes DCSD mode. Exact A13 (N104) 8N1 framing, pinout, and whether a standard DCSD cable suffices without an adapter are UNVERIFIED. | Project Cascadia (A10/A12 notes), matteyeux.com, commercial cable listing | low |
| 3. RP2350 usbliter8 board | The usbliter8 mirror uses Waveshare RP2350 USB-A (optionally with R13 removed) among four tested boards (USB-A, Zero, Pimoroni TINY2350, Raspberry Pi Pico 2); a third-party guide lists it as recommended. Key failure modes: USB-C cables, long cables, broken-LLB DFU entry, and QSPI flash cache-eviction timing shifts. No head-to-head reliability benchmark exists. | usbliter8 mirror (JoshAtticus/usbliter8), community/technical reports | high (board list & failure modes) / low (comparative reliability) |
| 4. DWC3 device mode on A13 | Mainline Linux carries apple,dwc3.yaml bindings and Apple DWC3 synchronous role-switch patches; USB networking/SSH work on iPhone 11 Linux 7.2, and OrchardLinux defaults to USB discovery. Specific A13/T8030 Hoolock-linux or Project-Cascadia gadget patches/quirks (role switch, VBUS, OTG) are UNVERIFIED. | OzLabs patchwork, mjmwired kernel bindings, Project Cascadia, OrchardLinux | unverified |
| 5. simpledrm on A13 | simpledrm (Linux 5.14+) drives firmware-provided framebuffers, and fbcon=rotate rotates only the text console. Exact A13 N104 framebuffer size, format, rotation, and OrchardLinux-documented SurfaceFlinger gaps (vsync, multiple planes) are UNVERIFIED. | Project Cascadia gallery, kernel/DRM docs, OrchardLinux j85 docs, Linux forums | low |
| 6. A13 touch panel | Multi-touch works on N104 Linux 7.2 with Project Sandcastle's Z2 multitouch driver/protocol credited as the starting point, and n104 IPSWs include a Multitouch FUD component. Exact touch IC part number, DT node, and runtime firmware/personality blob needs are UNVERIFIED. | Project Cascadia, ipadlinux.org, idevicerestore/qemu-t8030 logs | low |
| 7. NVMe on A13 under Linux | Internal storage works as Linux's disk on iPhone 11 Linux 7.2, erasing iOS if assigned to Linux. OrchardLinux A13 notes on safe read-only mounting, write-gates, and NVMe power-management issues are UNVERIFIED. | Project Cascadia, ipadlinux.org, OrchardLinux (j85 note) | unverified |
| 8. Android graphics without GPU | SwANGLE/LLVMpipe FPS on A13 is UNVERIFIED. For the display HAL, drm_hwcomposer (HWC2/HWC3) + minigbm is the standard mainline Android pair (with copy-to-dumb-buffers fallback for software renderers), while drmfb-composer (HWC2.1) is a simpler non-atomic fallback. Direct simpledrm validation on Android 16 is UNVERIFIED. | external_drmfb-composer, OpenBook graphics docs, mainline Android ports | low (composer) / unverified (SwANGLE) |
| 9. Build allow-list (Android 16) | AOSP defines required options in android-base.config (including android-6.12/android-base.config for Android 16); third-party porting notes observe memfd replacing ashmem and CONFIG_DMABUF_HEAPS replacing ion. The full verbatim delta beyond OrchardLinux's pinned defconfig is UNVERIFIED. | AOSP kernel/configs, third-party/mainline Android build configs | low |

## 1. IM4M requirements and SHSH blobs for A13 N104

For iPhone 11 (iPhone12,1), Project Cascadia documentation published via ipadlinux.org states that booting Linux requires "a real firmware ticket (an IM4M) for that phone". In standard Apple Image4 workflows referencing The Apple Wiki's IMG4 and APTicket documentation, an IM4M is extracted from a saved .shsh/.shsh2 blob using tools such as `img4tool -e -s shsh.shsh2 -m im4m` or `ipsw img4 im4m extract`. Thus, the SHSH blob is the saved ticket container (which also holds metadata such as the boot nonce `generator`), while the IM4M is the inner manifest embedded when personalizing Image4 payloads via `img4 -M IM4M -T <tag>`. On Project Cascadia's A12 XS Max track, by contrast, the boot chain patches iBSS with `--any-im4m`.

Generic Image4 boot and ramdisk tooling commonly references `rkrn` (kernelcache), `rdtr` (DeviceTree), and `rtsc` (trustcache). However, the exact complete list of IM4M tags required specifically by A13 N104—and the exact procedure for generating a fresh IM4M for N104—are UNVERIFIED: Project Cascadia's public overview does not publish its A13 IM4M tag breakdown, and iDroidik targets the iPhone 7 (iOS 15) via checkm8 + Project Sandcastle, not A13/N104.

## 2. DCSD serial cable and early console

Apple's S5L UART debug console operates at 115200 baud in other Project Cascadia bring-up tracks—explicitly documented for DCSD UART kernel logs on A10 (iPad 7) and in A12 (iPhone XR) UART notes warning that the S5L UART divisor can mis-scale a 3 Mbps host setting down to 1.5 Mbps. On Lightning devices, DCSD serial output is activated via the connector's Tristar/Hydra interface chip.

Beyond the 115200 baud rate, A13 N104-specific serial parameters are UNVERIFIED: the public teardown, repair, and bring-up sources reviewed here do not confirm N104's 8N1 line framing, exact DCSD pinout, or whether a standard Lightning DCSD cable works without an extra adapter. Note also that Project Cascadia explicitly cautions that A13 (N104/T8030) and A12 (N841/T8020) are not drop-in equivalents for device-tree or UART/driver setup.

## 3. RP2350 usbliter8 board selection and failure modes

Because usbliter8 abuses a low-level DWC2 USB controller timing and DMA defect in SecureROM, standard PC/Mac USB host controllers cannot generate the required malformed Setup-packet sequence. On A13 specifically, Pointer Authentication (PAC) requires additional exploit stages beyond A12: corruption of DART-related heap structures, manipulation of the panic-depth counter to prevent automatic reboots, and timed overwriting of the USB interrupt handler pointer in BSS.

The usbliter8 mirror (JoshAtticus/usbliter8) lists four tested RP2350 boards: Waveshare RP2350 USB-A, Waveshare RP2350 Zero, Pimoroni TINY2350, and Raspberry Pi Pico 2. The mirror authors state they use the Waveshare RP2350 USB-A (with resistor R13 optionally removed), and a third-party GSM write-up marks it as recommended for stability. No controlled head-to-head reliability benchmark across the four variants is publicly available; one community report notes a Waveshare RP2350 USB Mini working on iPhone X, XS, XR, and 11 Pro while failing on an iPad 9 (A2602).

Documented failure modes and constraints include the following:

_(The bullet list was not included in the supplied report text.)_

## 4. DWC3 device/gadget mode on A13

Mainline Linux includes the `apple,dwc3.yaml` device-tree binding, and upstream Apple Silicon patches address synchronous role switching in `usb: dwc3: apple`. Practically, USB networking and SSH work on iPhone 11 (A13) running Linux 7.2 in Project Cascadia, and OrchardLinux's `orchard shell`, `exec`, `push`, and `pull` commands discover running devices over USB by default.

However, specific A13/T8030 Hoolock-linux or Project-Cascadia patches and quirks for DWC3 role switching, VBUS handling, or OTG are UNVERIFIED. Project Cascadia's public overview credits Hoolock Linux, m1n1, and Asahi Linux without detailing DWC3 gadget-mode implementation, and OrchardLinux notes HoolockLinux as its A7–A11 kernel foundation alongside Project Cascadia for A12 and iPhone 11.

## 5. simpledrm on A13 and SurfaceFlinger requirements

Merged in Linux 5.14, `simpledrm` drives firmware-provided framebuffers (such as UEFI GOP, OpenFirmware, or bootloader-initialized buffers) through DRM/KMS. Project Cascadia's gallery documents Linux 7.2 booting from m1n1's proxy on `simpledrm` (though the excerpt does not explicitly identify the board), and OrchardLinux similarly relies on `simpledrm` during early bring-up on older boards such as `j85`. On DRM/KMS drivers generally, `fbcon=rotate:<n>` rotates only the text console rather than the underlying framebuffer.

Details specific to A13 N104 are UNVERIFIED: no retrieved OrchardLinux or kernel document gives the exact `simpledrm` framebuffer size, pixel format, or rotation exported on N104, nor explicitly enumerates OrchardLinux's `simpledrm` gaps for Android SurfaceFlinger (hardware vsync, multiple overlay/cursor planes). Conceptually, without a native Apple display controller driver—still a future milestone on Project Cascadia's A13 roadmap—SurfaceFlinger lacks multi-plane hardware overlay offloading and must compose layers in client/software mode.

## 6. A13 touch panel and firmware loading

Project Cascadia confirms that multi-touch works on iPhone 11 (n104ap / A13) under Linux 7.2 and credits Project Sandcastle's Z2 multitouch driver and protocol as the starting point for both the repository and the iPhone 11 port. On the iOS firmware side, extraction logs from idevicerestore and qemu-t8030 confirm that n104 IPSWs include a `Multitouch` FUD component.

Nevertheless, the exact N104 touch controller IC part number, Linux device-tree node, and runtime requirement for a firmware or personality blob are UNVERIFIED. While an online IODeviceTree dump mentions `"personality" = <"MTP_SYS">` and `"nova-touch"`, that document is not verified as belonging to an iPhone 11 (N104), and Project Cascadia's main README omits A13 touch-driver internals.

## 7. Internal NVMe on A13 under Linux

Project Cascadia and ipadlinux.org report that internal storage works as Linux's disk on iPhone 11 (A13, Linux 7.2), with the caveat that giving internal storage to Linux erases iOS. To avoid touching internal storage during early validation, Project Cascadia's A12 workflow relies on RAM-only boot transfers with no internal-storage writes.

OrchardLinux A13-specific notes on safely keeping NVMe read-only, write-gate mechanisms, or power-management issues are UNVERIFIED. Project Cascadia's public overview explicitly names NVMe only under its iPad 7 (A10) track and omits A13 storage driver details, while OrchardLinux's retrieved internal-storage write confirmation applies to `j85`, not `n104`.

## 8. Android graphics without a GPU driver

Practical performance (FPS, latency, CPU load) of SwANGLE / LLVMpipe on Apple A13 is UNVERIFIED. No A13-specific Android SwANGLE benchmarks were found in public reports; SwANGLE/LLVMpipe appears only in unrelated contexts such as Android 14 Lynx software rendering, Chromium `memfd_create` texture storage, and general CI/desktop runs.

For the Android composer and allocator pair on basic DRM KMS drivers, two options appear in open-source Android ports:

_(The option list was not included in the supplied report text.)_

## 9. Android 16 kernel config allow-list

AOSP defines required Android kernel options in `android-base.config` inside android.googlesource.com/kernel/configs, including Android 16-era `android-6.12/android-base.config` fragments (such as `android-gs-lynx-6.1-android16-dp/w/android-6.12` and `main/b/android-6.12`) alongside `android-base-conditional.xml`. Mainline Android ports running Linux 7.x consume `android-6.12/android-base.config` directly, with retrieved excerpts citing options such as `CONFIG_BLK_INLINE_ENCRYPTION=y`, `CONFIG_USB=y`, and `CONFIG_MODULES`. Two notable caveats surface in third-party and mainline Android porting notes: `memfd` replaces `ashmem` and `CONFIG_DMABUF_HEAPS` replaces `ion` on newer kernels (Mesa LLVMpipe also uses `memfd_create` for texture storage), and Binder requires monotonic time that never steps backward, with one `android-6.12` mainline build passing `binder.impl=rust` on the kernel command line.

Because the full verbatim `android-6.12/android-base.config` and `android-recommended.config` fragments—and OrchardLinux's pinned Linux 7.4.0 16 KiB-page defconfig—are not present in the public excerpts reviewed here, the exact config diff required beyond OrchardLinux's defconfig for Android 16 (BP2A.250605.031.A3) is UNVERIFIED.

## Pre-boot verification checklist

Before attempting your first Android 16 GSI boot on N104, verify the highest-risk gaps directly against your hardware and local checkouts:

_(The checklist items were not included in the supplied report text.)_

## Sources cited in the report

1. https://github.com/rzxvx/Project-Cascadia — rzxvx/Project-Cascadia: Native Linux on Apple Silicons (A5 - GitHub)
2. https://ipadlinux.org/ — iPad Linux: Run Linux on old iPads
3. https://gist.github.com/pwnerblu/642cb064620842eacc9c0e88a3e1ee70 — downgrade a7 devices (excluding iPad mini 3) to iOS 7.x tethered
4. https://sigreturn.com/blog/ios-chain-of-trust/ — iOS secure boot chain: SecureROM, iBoot, Image4, checkm8
5. https://gist.github.com/afastaudir8/8403ea30c780a8100a552c7fb2e8659f — 15downgradea12.md (GitHub Gist)
6. https://gist.github.com/pwnerblu/642cb064620842eacc9c0e88a3e1ee70 (same as source 3)
7. https://github.com/Orangera1n/spironolactone/blob/main/makebootfiles.sh — makebootfiles.sh (Orangera1n/spironolactone)
8. https://kaidenac.com/posts/making-ramdisks-for-ios-8-0-16-3-1-on-64-bit-checkm8-devices/ — Making ramdisks for iOS 8.0 – 16.3.1 on 64-bit checkm8 devices
9. https://sigreturn.com/blog/ios-chain-of-trust/ (same as source 4)
10. https://github.com/rzxvx/Project-Cascadia/blob/main/devices/a12/README.md — Project-Cascadia/devices/a12/README.md at main (GitHub)
11. https://github.com/salaman/tsv-lineage/blob/master/BoardConfig.mk — tsv-lineage/BoardConfig.mk at master (GitHub)

The full source list is also in `docs/references.md`.
