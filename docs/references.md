# References

All sources were checked on **2026-12-26**. Public project claims are self-reported unless a lab record here says `LOCAL`. This project did not execute any exploit, download firmware, or modify a device for this document.

## Apple platform security

1. Apple, "Boot process for iPhone and iPad devices." https://support.apple.com/guide/security/boot-process-for-iphone-and-ipad-devices-secb3000f149/web — BootROM root of trust, iBoot verification, A9-and-earlier LLB, baseband/SEP notes, DFU/Recovery.
2. Apple, "The Secure Enclave." https://support.apple.com/guide/security/the-secure-enclave-sec59b0b31ff/web — SEP isolation, SEPROM, Memory Protection Engine, A13 Boot Monitor and SCIP, UID/GID, OS-bound keys.
3. Apple, "Operating system integrity." https://support.apple.com/guide/security/operating-system-integrity-sec8b776536b/web — PAC, PPL, SCIP, KIP.
4. Apple, "Apple SoC security." https://support.apple.com/guide/security/apple-soc-security-sec87716a080/web — feature table by SoC generation.

## checkm8

5. CERT/CC, "VU#941987 — Apple devices vulnerable to arbitrary code execution in SecureROM." https://kb.cert.org/vuls/id/941987 — A5 through A11 only.
6. ZDNet, "New checkm8 jailbreak released for all iOS devices running A5 to A11 chips." https://www.zdnet.com/article/new-checkm8-jailbreak-released-for-all-ios-devices-running-a5-to-a11-chips — states that A12 and A13 are not affected.
7. The Apple Wiki, "checkm8." https://theapplewiki.com/wiki/Checkm8_Exploit — affected range and exploitation notes.

## usbliter8 (A12/A13 entry)

8. Paradigm Shift, "usbliter8" write-up. Original page https://ps.tc/pages/blog-usbliter8.html returned "Unavailable" when checked. Archived copy: https://web.archive.org/web/20260719005132/https://ps.tc/pages/blog-usbliter8.html — primary write-up is unavailable live; treat as `REPORTED`.
9. `JoshAtticus/usbliter8` mirror. https://github.com/JoshAtticus/usbliter8 — README: A12/A13/S4/S5, RP2350 required, RP2040 does not work on A13, hardware and timing notes. No license file was visible in the top-level listing on the check date.
10. `Elcomsoft/usbliter8` mirror. https://github.com/Elcomsoft/usbliter8 — README and limitations; no license file was visible in the top-level listing on the check date.
11. The Hacker News, "Unpatchable 'usbliter8' Exploit Breaks Apple A12 and A13 SecureROM Boot Chain" (19 June 2026). https://thehackernews.com/2026/06/unpatchable-usbliter8-exploit-breaks.html — secondary reporting on scope and RP2350 hardware.
12. SecurityWeek, "New Exploit Bypasses Apple's Boot Defenses, Affects Millions of iPhones" (22 June 2026). https://www.securityweek.com/new-exploit-bypasses-apples-boot-defenses-affects-millions-of-iphones — secondary reporting; notes that the SEP is not directly compromised.

## A13 Linux baselines

13. Project Cascadia, "Cascadia on Apple A13 — iPhone 11." https://github.com/rzxvx/Project-Cascadia/blob/main/devices/a13/README.md — boot chain, working hardware, limits, tethered status.
14. Project Cascadia, "Quickstart — iPhone 11." https://github.com/rzxvx/Project-Cascadia/blob/main/devices/a13/docs/QUICKSTART.md — lab inputs, IM4M tags, host tools, boot and write warnings.
15. Project Cascadia, "Roadmap — iPhone 11 (N104AP, A13)." https://github.com/rzxvx/Project-Cascadia/blob/main/devices/a13/docs/ROADMAP.md — boot sequence and 16K/no-PAC kernel notes.
16. OrchardLinux, "A13 (T8030): iPhone 11, 11 Pro, 11 Pro Max, SE (2nd generation), iPad 9." https://github.com/OrchardLinux/orchard/blob/main/docs/bring-up/a13.md — N104 boot record, working blocks, open issues, boot route, firmware notes.
17. OrchardLinux, `n104` device record. https://github.com/OrchardLinux/orchard/blob/main/devices/n104/device.toml — feature states and test evidence.
18. OrchardLinux repository. https://github.com/OrchardLinux/orchard — project scope, supported hardware, credits, license location.

## Earlier Android/Linux ports

19. Project Sandcastle, status and support matrix. https://projectsandcastle.org/status — A10 support, hardware limits, iPhone 11 column showing CPU "No" at the time of the page.
20. Project Sandcastle repository. https://github.com/corellium/projectsandcastle — loader and tools; A10 Linux/Android baseline.
21. Project Sandcastle, "The Making Of." https://projectsandcastle.org/history — history of the A10 port.
22. iDroidik, "Architecture." https://github.com/Aisamo-fi/iDroidik/blob/main/docs/ARCHITECTURE.md — A10 checkm8/PongoOS chain, Android 16 GSI, ANGLE + SwiftShader, persistent data.
23. iDroidik, "Technical notes." https://github.com/Aisamo-fi/iDroidik/blob/main/docs/TECHNICAL-NOTES.md — 16K pages, page-size-agnostic GSI, legacy binder devices.
24. x-droid. https://github.com/martepato/x-droid — A11 checkm8 → pongoOS → m1n1 → Linux → LineageOS 23.2, custom A11 display/GPU, remaining gaps.

## Android software rendering and 16K pages

25. Android Open Source Project, "16 KB page size." https://source.android.com/docs/core/architecture/16kb-page-size/16kb — Android 15+ support, 16K kernels, alignment.
26. Android Developers, "Generic System Image releases." https://developer.android.com/topic/generic-system-image/releases — GSI baseline reference.
27. FOSDEM 2025, "AOSP bring-up using Software Rendering" (slides). https://archive.fosdem.org/2025/events/attachments/fosdem-2025-6191-aosp-bring-up-using-software-rendering/slides/237830/FOSDEM_a_rpJKBio.pdf — SwANGLE, virtual KMS, SKIA GL note, shader pre-run cache.
28. Mainline4Lumia, "Android tips." https://mainline4lumia.github.io/guides/android — framebuffer-only Android path, composer and gralloc components, ANGLE + SwiftShader.
29. SwiftShader documentation. https://swiftshader.googlesource.com/SwiftShader/+/HEAD/docs/Index.md — CPU Vulkan implementation and Android use.
30. Google SwiftShader repository. https://github.com/google/swiftshader — ANGLE layered on SwiftShader (SwANGLE).

## Open-question research sources (2026-12-26)

The report for the remaining open questions is saved at `docs/08-research-report.md`. These URLs are the new sources cited by that report.

31. Project Cascadia repository. https://github.com/rzxvx/Project-Cascadia — top-level repository.
32. iPad Linux. https://ipadlinux.org/ — Project Cascadia public overview; states that iPhone 11 Linux requires a real IM4M for that phone.
33. pwnerblu, "Downgrade A7 devices (excluding iPad mini 3) to iOS 7.x tethered." https://gist.github.com/pwnerblu/642cb064620842eacc9c0e88a3e1ee70 — Image4/checkm8 boot notes.
34. SigReturn, "iOS chain of trust: SecureROM, iBoot, Image4, checkm8." https://sigreturn.com/blog/ios-chain-of-trust/ — Image4 manifest context.
35. afastaudir8, "15downgradea12.md." https://gist.github.com/afastaudir8/8403ea30c780a8100a552c7fb2e8659f — A12 boot-chain notes.
36. Orangera1n, spironolactone `makebootfiles.sh`. https://github.com/Orangera1n/spironolactone/blob/main/makebootfiles.sh — Image4 boot-file tooling.
37. kaidenac, "Making ramdisks for iOS 8.0 – 16.3.1 on 64-bit checkm8 devices." https://kaidenac.com/posts/making-ramdisks-for-ios-8-0-16-3-1-on-64-bit-checkm8-devices/ — ramdisk and Image4 workflow notes.
38. Project Cascadia, A12 README. https://github.com/rzxvx/Project-Cascadia/blob/main/devices/a12/README.md — A12 route, `--any-im4m` note; A12 is not a drop-in equivalent for A13.
39. salaman, tsv-lineage `BoardConfig.mk`. https://github.com/salaman/tsv-lineage/blob/master/BoardConfig.mk — Android port build config reference.
40. Android Open Source Project, kernel configs. https://android.googlesource.com/kernel/configs — `android-base.config`, `android-6.12/android-base.config`, `android-base-conditional.xml`, `android-recommended.config`.

## Evidence notes

- **checkm8:** multiple independent sources agree that A5 through A11 are affected and A12/A13 are not. This is a verified public baseline.
- **usbliter8:** the public PoC and reporting establish that a tethered A12/A13 physical entry exists. The original source is not currently reachable. Mirrors are available, but their license status is unresolved. Treat the tool as a fragile external dependency.
- **SEP:** Apple's documentation and the public reporting agree that the A13 entry does not compromise the SEP. SEP access is a permanent non-goal.
- **A13 Linux:** Orchard and Cascadia are independent public projects that report iPhone 11 boots through the same broad chain. Their reports are strong evidence that the path is feasible. They are not evidence that our unit, host, and inputs will pass. Reproduce them before relying on them.
- **A13 Android/GSI:** no public port was found in the sources checked. If one appears later, evaluate it before M4.
- **Older ports:** Project Sandcastle, iDroidik, and x-droid are used for architecture and software-rendering patterns only. Their entry methods and hardware code do not transfer to A13.
- **Tool versions:** version numbers from public recipes (for example `ipsw` 3.1.714 and Pico SDK 2.2.0) are reference pins, not endorsements. Recheck the source and record the hashes.
- **Research report:** the 2026-12-26 question-by-question report for the remaining open questions is saved at `docs/08-research-report.md`.
