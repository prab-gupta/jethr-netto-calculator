# 09 — Cloud session continuation plan

This document defines what an isolated cloud session (without USB, physical `N104-01`, RP2350 `usbliter8`, or operator Apple firmware/SHSH files) can safely execute while physical M1–M3 gates proceed on the local macOS lab host. All untested hardware, boot, kernel-runtime, and Android runtime claims remain `UNVERIFIED`.

## Environment split and invariants

| Dimension | Local macOS lab host | Cloud session |
|---|---|---|
| Hardware / USB | Holds `N104-01`, IPSW `18.6.2` (`22G100`), saved SHSH, Docker Desktop (`arm64`) | No USB, no phone, no DFU/RP2350, no IPSW/SHSH/IM4M |
| Active ownership | Gate `G1` (M1 extraction + DFU identity), `G2` (`loader.sh --boot`), `G3A` (`kernel.sh --boot`) | Static verification, research closure, offline checkers, build-ergonomics, M4 host prep |
| Container engine | Docker `29.9.2` verified (`113s`, `110s`, `112s` builds) | May lack Podman/Docker — check `scripts/host-doctor.sh` first; skip `build.sh kernel` if absent |
| Forbidden in git | Apple firmware, SHSH, IM4M, IPSW, calibration, `ECID`, serials, `usbliter8`/exploit code, local `manifests/blobs.json` edits | Same hard ban; never fabricate placeholder blobs or forge tickets |

**Hard rules for every cloud commit:**

1. Keep all eight pinned entries in `manifests/upstreams.json` and `build-drivers/boot-pins.sh` intact unless an owner decision (`D-00X`) approves an update.
2. Never claim a kernel build or device step passed without direct exit-0 tool output in the same environment. Label unbooted behavior `UNVERIFIED`.
3. Do not mix Orchard (`18.6.2`) and Cascadia (`16.4`) artifacts (D-003), and keep M3A's `orchard_apple16k_defconfig` unmodified (`build-drivers/kernel.sh`) so G3A baselines stay clean.
4. Run `bash scripts/verify.sh` before every commit and confirm exit `0`.

## Current baseline entering cloud phase

- Branch `main` carries macOS arm64 Docker host enablement, Linux `7.4.0` (`a5ff1e55eb99`) container build reproducibility diagnostics (`Image` differs only on 62 bytes of unset `KBUILD_BUILD_HOST`/`KBUILD_BUILD_TIMESTAMP`, GNU build-id, and embedded default initramfs cpio mtimes; `bootargs.txt`, `config.gz`, `initramfs.cpio.gz`, and `t8030-n104.dtb` reproduce byte-for-byte), updated open-question state, and research summary (`docs/handoff.md`).
- Pinned release asset hazard: `out/kernel-work/tools/m1n1-idevice.macho` and `busybox` from `OrchardLinux/orchard` `dev-20261225.2229` sit at the edge of upstream's 5-release `dev-*` retention window; do not overwrite the local cache strategy in `build-drivers/kernel.sh` or `build-drivers/loader.sh` without verifying release availability.
- Open questions still `UNVERIFIED` (`14`): `OQ-02`, `OQ-03`, `OQ-05` through `OQ-12`, `OQ-14`, `OQ-15`, `OQ-17`, `OQ-20`.

## Cloud-executable workstreams

Run these independently or in parallel branches; none require a phone or Apple IPSW.

### C1. Close `docs/08-research-report.md` gaps and draft M4B kernel config delta (`OQ-09`)

- **Goal:** Recover or verify from primary sources the three missing list bodies noted in `docs/08-research-report.md` (Section 3 RP2350 failure modes, Section 8 composer/allocator options, and Pre-boot verification checklist), and determine the exact Linux config delta required for Android 16 (`BP2A.250605.031.A3`, D-004).
- **Tasks:**
  1. Fetch AOSP `android-6.12/android-base.config` and `android-base-conditional.xml` (pinned to a recorded commit/URL in `docs/references.md`) alongside `orchard_apple16k_defconfig` from pinned `OrchardLinux/linux` (`a5ff1e55eb99`).
  2. Diff every required/conditional Android 16 config symbol (`binder`, `memfd`, `CONFIG_DMABUF_HEAPS`, PSI, cgroups, security, USB gadget FunctionFS, networking) against `orchard_apple16k_defconfig` (`637` lines) without altering M3A's driver.
  3. Record the delta and rationale in `kernel/configs/n104-android16.fragment` (or document open `UNVERIFIED` items in `kernel/README.md` / `docs/09-cloud-continuation-plan.md` follow-up) marked `UNVERIFIED` for runtime behavior.
- **Done criteria:** Missing sections in `docs/08-research-report.md` resolved with verified citations or explicitly confirmed absent upstream; complete config delta table documented; `bash scripts/verify.sh` exits `0`.

### C2. Full 16K ELF & ABI audit harness for pinned Android 16 GSI (`OQ-13` / G4B prep)

- **Goal:** Upgrade the 8-binary spot check in D-004 (`aosp_arm64-exp-BP2A.250605.031.A3-13578795-82277143.zip`, SHA-256 `82277143...`) into a repeatable offline audit script covering all boot-path ELF binaries and shared libraries.
- **Tasks:**
  1. Add a standalone Python verifier (`scripts/verify_elf16k.py`, matching `verify_blobs.py` style with `--self-test`) checking ELF64 AArch64 (`e_machine == 183`), zero 32-bit ELFs, and `PT_LOAD` `p_align >= 0x4000` (`16384` bytes), and wire its `--self-test` into `scripts/verify.sh`.
  2. If the cloud host can fetch Google's public pinned GSI archive (`8227714351abe504eb27920d0e95c1b672722d2b7c9c9610dad2aee768624add`, non-Apple, keep under gitignored `external/aosp-gsi/`), extract `system.img` read-only and audit every `/system/{bin,lib64,apex}` ELF binary and library, storing the non-binary summary report under `docs/`.
- **Done criteria:** `scripts/verify_elf16k.py --self-test` runs inside `bash scripts/verify.sh` (exit `0`), full GSI ELF audit report checked in (or documented if cloud container lacks `simg2img`/FUSE/loop tools), and zero binaries committed.

### C3. Formalize `OQ-20` reproducibility allow-list and optional `Image` determinism design

- **Goal:** Decide cleanly whether `build-drivers/kernel.sh` should keep host-independent timestamp variance documented (`OQ-20` allow-list) or add explicit deterministic `KBUILD_BUILD_TIMESTAMP`, `KBUILD_BUILD_HOST`, `KBUILD_BUILD_USER`, and fixed embedded initramfs timestamps.
- **Tasks:**
  1. Inspect why Linux 7.4.0's embedded default initramfs cpio mtimes varied across builds (`gen_initramfs.sh` / `KBUILD_BUILD_TIMESTAMP` vs `-t` flag) in `OrchardLinux/linux` (`a5ff1e55eb99`).
  2. Write a concrete `D-00X` proposal (either extending `docs/05-reproducibility.md` with the formal `OQ-20` allow-list or proposing exact `KBUILD_*` env additions for operator review before modifying `build-drivers/kernel.sh`).
- **Done criteria:** Proposal reviewed cleanly against `docs/05-reproducibility.md` without unverified claims; `bash scripts/verify.sh` passes.

### C4. Host & runbook portability hardening (`macOS` + Linux)

- **Goal:** Eliminate remaining macOS host friction spotted during lab host onboarding so future M1/M2/M3 runs have clean tooling and accurate instructions.
- **Tasks:**
  1. Update `scripts/host-doctor.sh` so macOS reports real physical memory via `sysctl -n hw.memsize` instead of `memory: unknown`.
  2. Audit `lab/m2-runbook.md` and `lab/m3-runbook.md` for Linux-only serial paths (note `/dev/cu.usbmodem*` alongside `/dev/ttyACM*` on macOS, plus GNU/BSD CLI differences) and verify `shellcheck` / `bash -n` across `scripts/*.sh` and `build-drivers/*.sh`.
  3. Add an offline verification mode or clear warning in `build-drivers/boot-pins.sh` / `--check` notes covering `dev-20261225.2229` retention.
- **Done criteria:** `bash scripts/verify.sh` and `bash scripts/host-doctor.sh` exit `0` without regressions on Linux and macOS.

### C5. M4A/M4B architecture prep (`hal-stubs/` & graphics decision rubric)

- **Goal:** Prepare concrete fail-closed stub scaffolding and `OQ-14` (`drm_hwcomposer` + `minigbm` vs `drmfb-composer` vs minimal fbdev presenter) evaluation criteria without writing speculative hardware drivers.
- **Tasks:**
  1. Cross-check `hal-stubs/manifest.json` (`internal-audio`, `camera`, `cellular`, `gnss`, `nfc`, `biometrics`, `vibrator`, `sensors`, `native-gpu` — all `FAIL_CLOSED` returning `UNSUPPORTED`) against Android 16 GSI VINTF/AIDL requirements (`D-004`) so surfaceflinger/boot does not crash waiting on intentionally stubbed services.
  2. Write an M4A probe checklist (`modetest`, `DRM_IOCTL_MODE_CREATE_DUMB`, page-flip/atomic commit checks, stride/format/rotation readouts) so G4A collects decisive evidence in one session.
- **Done criteria:** `hal-stubs/` audit passes `scripts/verify_repo.py`, stub policy invariants (`fake_success: false`, `sep_access: false`, `modem_access: false`, `persistent_storage: false`) remain enforced, and `bash scripts/verify.sh` exits `0`.

## Cloud-to-Lab handoff checklist (before returning control to macOS lab host)

1. Confirm `bash scripts/verify.sh` exits `0`.
2. Confirm `git status --short` shows zero untracked binaries, IPSWs, blobs, logs, or `manifests/blobs.json` edits.
3. Update `docs/handoff.md` with completed `C1`–`C5` commit hashes, remaining `UNVERIFIED` OQs, and whether a Docker build test (`scripts/build.sh kernel`) is needed on the Mac after pulling.
4. Keep operator M1/M2/M3 lab state (`out/kernel-work/tools/`, `external/blobs/`, local `manifests/blobs.json`) independent: on return to the Mac, fast-forward `main` and re-run `bash scripts/verify.sh` before connecting `N104-01`.
