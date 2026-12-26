# iPhone 11 (A13) Android research project

Engineering plan and repository scaffold for an experimental, research-grade Android port to the iPhone 11. The target is `iPhone12,1` / `N104` / Apple A13 (`T8030`).

**Status: plan scaffold with two pinned build drivers (M2 loader, M3 kernel).** This repository contains no exploit code, no Apple firmware, and no tested boot on a phone. The M2 driver builds the N104 boot set on the host; the M3 driver defines the pinned kernel, DTB, and initramfs build and fails closed without its toolchain container. No lab device has been tested by this project. Every result that needs our own hardware is marked `UNVERIFIED`.

## What this project is

The end goal is a tethered research image that reaches an AOSP/GSI launcher with CPU rendering. The path is staged: host tools, RAM handoff, Linux, then Android.

This project does **not** aim to ship a daily-driver ROM. It does **not** aim to break the Secure Enclave (SEP), unlock Activation Lock, enable cellular service, or create a new BootROM exploit chain.

## Baseline facts checked on 2026-12-26

These facts come from public sources. They are inputs to the plan, not results from our lab.

| Topic | Public evidence | What it means for this project |
|---|---|---|
| checkm8 | Affects A5 through A11 only. It does not affect A12 or A13. [CERT](https://kb.cert.org/vuls/id/941987) | checkm8 is an architecture reference only. Do not use it or assume it on A13. |
| A13 BootROM entry | `usbliter8` is a public, tethered A12/A13 SecureROM capability. It needs physical USB access, DFU mode, and an RP2350 board. It does not compromise the SEP. The original write-up and repository were unavailable when checked; mirrors exist. No license file was visible in the mirrors. | Treat `usbliter8` as a fragile external tool, not as project code. If it cannot be obtained and used lawfully, the device work stops. |
| A13 Linux | Project Cascadia and OrchardLinux report Linux on iPhone 11 through `usbliter8` → patched iBSS → m1n1 → Linux with 16K pages. Reported working blocks: framebuffer console, touch, USB serial and network, Wi-Fi, Bluetooth, battery data, and read-only NVMe. | Use this published path as the baseline. Do not write a new first-stage bootloader. |
| A13 Android | No public A13 Android/GSI port was found in the sources checked. The nearest public work is Linux with a desktop. | The software-rendered GSI layer is the main new work after the Linux baseline is reproduced. |
| Display and GPU | A13 Linux uses `simpledrm` on the framebuffer left by iBoot. No native display driver and no GPU driver are reported. | Android must start with CPU composition. GPU work is outside this plan. |
| Power | CPU frequency scaling is disabled in public A13 work because of hangs. Suspend and USB recovery have open issues. At 100% charge on cable, charging stops and the SMC logs an overcharge warning. | Power and charging safety are hard gates. Treat the device as unstable and supervised. |

Source links and access notes are in [docs/references.md](docs/references.md).

## Plan at a glance

| Phase | Name | Main result |
|---|---|---|
| M0 | Guardrails and evidence baseline | Scope, safety rules, device rules, and a dated evidence list |
| M1 | Host tooling and research harness | Repeatable input extraction, hashing, serial/framebuffer capture, and locks |
| M2 | Stage-0 handoff | Published RAM chain reaches m1n1 console on our device |
| M3 | Linux bring-up | Serial shell, framebuffer, touch, USB network, read-only storage |
| M4 | Android GSI with software rendering | Launcher on the panel with CPU rendering and fail-closed HAL stubs |

The full plan, with exit criteria, artifacts, and failure modes, is in [docs/03-milestones.md](docs/03-milestones.md).

## Read in this order

1. [docs/00-scope.md](docs/00-scope.md) — scope, non-goals, evidence rules.
2. [docs/01-architecture-and-boundaries.md](docs/01-architecture-and-boundaries.md) — boot path and lock/threat matrix.
3. [docs/02-precedents.md](docs/02-precedents.md) — what transfers from earlier projects and what does not.
4. [docs/03-milestones.md](docs/03-milestones.md) — phased plan and gates.
5. [docs/04-repo-layout.md](docs/04-repo-layout.md) — directory ownership and repository rules.
6. [docs/05-reproducibility.md](docs/05-reproducibility.md) — inputs, hashes, pins, and rebuild checks.
7. [docs/06-open-questions-and-lab.md](docs/06-open-questions-and-lab.md) — open questions and lab list.
8. [docs/references.md](docs/references.md) — sources and evidence notes.
9. [docs/07-decisions.md](docs/07-decisions.md) — owner decisions, route choice, and GSI choice.

## Repository map

```text
loader/          boot path integration notes and local-only inputs (no exploit code)
kernel/          kernel config fragments and patches against a pinned upstream
device-trees/    N104 device facts, overlays, and validation notes
hal-stubs/       fail-closed Android HAL stub policy and manifest
scripts/         checks, build gate, host doctor, hash tool
build-drivers/   pinned M2 loader and M3 kernel drivers (loader.sh, kernel.sh)
manifests/       blob and upstream pin manifests
docs/            plan and evidence
lab/             lab rules and run record template
external/        local-only inputs; never committed
```

See [docs/04-repo-layout.md](docs/04-repo-layout.md).

## Rules

- Use `usbliter8` as an external tool only. Do not copy, rebuild, or redistribute it until its license and provenance are cleared.
- Do not commit Apple firmware, SHSH blobs, IM4M tickets, device identifiers, or calibration data.
- Do not write to iOS partitions, firmware areas, or calibration areas during M1 to M3. The baseline is RAM-only and read-only.
- Do not claim that the SEP is broken. It is not. The SEP stays on its own signed path and its services are unavailable to Linux.
- Do not treat a public instruction or source as permission to use it. Confirm the license and the law for your location.
- Stop on thermal, battery, or charging anomalies. The battery is a safety risk, not only a test risk.

## Checks

Run the static checks:

```bash
scripts/verify.sh
```

Run the host readiness report:

```bash
scripts/host-doctor.sh
```

Show the build gate and prepare the M2 payload:

```bash
scripts/build.sh plan
scripts/build.sh loader --dry-run
scripts/build.sh loader             # prepare out/loader/payload + SHA256SUMS, no device access
build-drivers/loader.sh --check     # report pinned tool, data, and payload state, no network
build-drivers/loader.sh --boot      # device day: prepare, then start m1n1 on the attached N104

scripts/build.sh kernel --dry-run   # show kernel build inputs and blockers
build-drivers/kernel.sh --check     # report kernel pins, host engine, output, and boot-tool state, no network
scripts/build.sh kernel             # build out/kernel/ in the pinned clang-19 container; needs Podman or Docker
build-drivers/kernel.sh --boot      # device day: verify out/kernel/ and start the M3A handoff; no container needed
```

Expected results now:

- `scripts/verify.sh` passes. It checks the scaffold, manifests, hash tool, and blob checker.
- `python3 scripts/verify_pins.py --require` passes: all eight upstream entries are pinned.
- `scripts/build.sh loader` prepares `out/loader/` with the pinned Orchard CLI and data. It needs network for the pinned fetches and fails closed on any pin, hash, or output mismatch. It does not touch a phone.
- `scripts/build.sh kernel` fails closed with exit 2 when neither Podman nor Docker is present: the M3 kernel builds only in the pinned clang-19 toolchain container. On a host with an engine it fetches the pinned Linux 7.4.0 source, Orchard data, and BusyBox, checks every hash, builds `Image`, `t8030-n104.dtb`, `config.gz`, and `initramfs.cpio.gz`, and writes `out/kernel/SHA256SUMS`. The kernel has not been built or booted yet (`UNVERIFIED`).
- `build-drivers/kernel.sh --boot` fails closed with exit 2 when `out/kernel/` is missing or does not match its hashes, and does not fetch or touch a phone in that case. On device day it checks the pinned Orchard CLI, Orchard data, and m1n1 Mach-O and runs the handoff; it has not been tested on a phone.
- `python3 scripts/mk_initramfs.py --self-test` passes; two test builds with the pinned BusyBox gave identical SHA-256.
- `build-drivers/loader.sh --boot` is for device day only; it needs the N104 in pwned DFU mode and has not been tested on a phone yet.

## License

No project license has been selected. Add one before accepting outside contributions or redistributing project files. External components keep their own licenses.
