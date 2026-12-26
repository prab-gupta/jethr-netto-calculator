# kernel/ — A13 Linux configuration and patches

This directory holds our kernel config fragments and patch series on top of a pinned upstream A13 Linux tree. It does not vendor a kernel tree.

## Baseline requirements

- AArch64 Linux built with **16K pages** (`CONFIG_ARM64_16K_PAGES`).
- No PAC and no BTI, matching the public A13 Linux configuration.
- N104 device tree compatible with `apple,n104`.
- CPU frequency scaling disabled for the first milestones (`cpufreq.off=1` in the public baseline).
- Fixed clocks. No suspend-to-idle in gate tests.
- An initramfs root for M3. No automatic writable NVMe mount.
- USB DWC3 device mode for serial and network.
- `simpledrm` and framebuffer console for display bring-up.
- For M4: binder support, including legacy binder device nodes if first-stage init needs them, plus the page-size- and graphics-memory features Android requires. Add these as reviewed patches, not blind config flips.

## What belongs here

- `configs/n104-16k.fragment` — the reviewed config fragment, once created.
- `patches/NNNN-subsystem-summary.patch` — small patch series with a clear upstream base.
- `README.md` — build inputs, commit pins, commands, and known limits.

## What does not belong here

- A full kernel source tree.
- Firmware binaries, calibrated data, or device identifiers.
- A 4K config. An Android 16K page kernel is required.
- Unreviewed "make it boot" patches with no explanation.

## Build contract

A real kernel build must produce:

```text
out/kernel/Image
out/kernel/t8030-n104.dtb
out/kernel/config.gz
out/kernel/initramfs.cpio.gz
out/kernel/SHA256SUMS
```

`scripts/build.sh kernel` calls `build-drivers/kernel.sh` after the pin and blob checks pass. The driver is added when M3A starts. Until then, the build gate fails closed.

## Status

- Public A13 kernels are reported by Project Cascadia and OrchardLinux. Their trees and configs are pinned in `manifests/upstreams.json` only after selection.
- Our kernel has not been built or booted on the lab unit. All device behavior is `UNVERIFIED` here.
- For the exact gate criteria, see [docs/03-milestones.md](../docs/03-milestones.md), M3A through M4B.
