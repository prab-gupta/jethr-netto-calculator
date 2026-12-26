# Handoff — A13 iPhone 11 (N104) research project

This document lets a new operator take over the project. Read it before you touch the device.

## Current state (2026-12-26)

- Branch: `freebuff/eace2045ad4872024bca7669`. `main` is at the same commit.
- Latest commit: `1982b17` (Add missing stop rules to M2 and M3 runbooks).
- No device work has started. No kernel has been built. `out/` contains only `loader/` if anything.
- `scripts/verify.sh` passes on a host with no container engine and no USB.

## What is done

- Plan scaffold, manifests, checkers, and two real build drivers (`build-drivers/loader.sh`, `build-drivers/kernel.sh`).
- Shared boot pins in `build-drivers/boot-pins.sh`, checked by `scripts/verify_boot_pins.py`.
- M1 run-record template in `lab/m1-record-template.md`.
- Open questions OQ-01, OQ-04, OQ-19 updated from research. OQ-20 reverted to UNVERIFIED.
- M2 and M3 runbooks reviewed; stop rules added per D-001.

## Key decisions

- D-001 to D-006 in `docs/07-decisions.md`. Owner/operator is the owner. Single-device risk accepted. Stop rules: 45 °C battery, 30-80 % charge, RAM root with read-only NVMe, stop after 2 failed sessions, power-cycle and confirm stock iOS.
- D-002: `usbliter8` from `JoshAtticus/usbliter8` mirror, release `rp2350`, not vendored.
- D-003: primary route OrchardLinux, iOS 18.6.2 / 22G100; fallback Cascadia 16.4 / 20E247.
- D-004: GSI Android 16 AOSP ARM64 `BP2A.250605.031.A3`, sha256 `8227714351abe504eb27920d0e95c1b672722d2b7c9c9610dad2aee768624add`.
- D-005: M2 driver pins. D-006: M3 driver pins.

## Open questions still UNVERIFIED

OQ-02, OQ-03, OQ-05 through OQ-18. See `docs/06-open-questions-and-lab.md`. Device or counsel work is needed.

## Next steps (not started)

1. On a host with Podman or Docker: run `scripts/build.sh kernel` twice and compare `out/kernel/SHA256SUMS`.
2. Operator runs M1 extraction (IPSW + SHSH + N104 identity) using `lab/m1-record-template.md`, then `verify_blobs.py`.
3. Resolve OQ-02, OQ-04 (done), OQ-05 before M1.
4. Device day per `lab/m2-runbook.md` with `build-drivers/loader.sh --boot`.
5. Device day per `lab/m3-runbook.md` with `build-drivers/kernel.sh --boot`.

## How to verify the repo

```bash
scripts/verify.sh
```

It must exit 0 before any commit.

## Safety rules

- Do not commit Apple firmware, SHSH, IM4M, IPSW, or calibration data.
- Do not commit exploit source or binaries.
- Do not run device work without the stop rules in D-001.
- Label unverified results `UNVERIFIED`.

## Files to read first

- `docs/07-decisions.md`
- `docs/03-milestones.md`
- `docs/06-open-questions-and-lab.md`
- `lab/m2-runbook.md` and `lab/m3-runbook.md`
- `lab/evidence-template.md`
EOF