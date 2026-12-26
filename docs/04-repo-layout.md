# 04 — Repository layout

## Tree

```text
a13-iphone11-rd/
├── README.md
├── .gitignore
├── docs/
│   ├── 00-scope.md
│   ├── 01-architecture-and-boundaries.md
│   ├── 02-precedents.md
│   ├── 03-milestones.md
│   ├── 04-repo-layout.md
│   ├── 05-reproducibility.md
│   ├── 06-open-questions-and-lab.md
│   ├── 07-decisions.md
│   └── references.md
├── loader/
│   ├── README.md
│   ├── chain-of-trust.md
│   └── entry-tool.md
├── kernel/
│   ├── README.md
│   ├── bootargs.txt
│   ├── initramfs/init
│   ├── configs/.gitkeep
│   └── patches/.gitkeep
├── device-trees/
│   ├── README.md
│   └── n104/README.md
├── hal-stubs/
│   ├── README.md
│   └── manifest.json
├── scripts/
│   ├── build.sh
│   ├── host-doctor.sh
│   ├── verify.sh
│   ├── verify_repo.py
│   ├── verify_blobs.py
│   ├── verify_pins.py
│   ├── verify_boot_pins.py
│   ├── hash_tree.py
│   └── mk_initramfs.py
├── build-drivers/
│   ├── boot-pins.sh
│   ├── loader.sh
│   └── kernel.sh
├── manifests/
│   ├── README.md
│   ├── blobs.json
│   └── upstreams.json
├── lab/
│   ├── README.md
│   ├── device-register.md
│   ├── evidence-template.md
│   ├── m1-record-template.md
│   ├── m2-runbook.md
│   └── m3-runbook.md
├── external/
│   ├── README.md
│   └── blobs/.gitkeep
├── out/                  generated, gitignored
└── logs/                 generated, gitignored
```

`build-drivers/` holds one pinned driver per stage. `loader.sh` is present for M2 (D-005): it builds the N104 boot set with the pinned Orchard CLI and can start m1n1 on the phone. `kernel.sh` is present for M3A (D-006): it builds the pinned 7.4.0 kernel, N104 DTB, and initramfs in the pinned clang-19 toolchain container and fails closed without it. The Orchard CLI, Orchard data, and m1n1 pins live once in `build-drivers/boot-pins.sh`; both drivers source it, and `scripts/verify_boot_pins.py` checks the values against `manifests/upstreams.json`. `scripts/build.sh <stage>` fails closed for stages without a driver.

## Directory ownership

| Path | Owns | Must not contain | Typical inputs | Typical outputs |
|---|---|---|---|---|
| `loader/` | Boot path integration notes, chain-of-trust record, local payload manifests, and small documented patches that stay inside the published path | BootROM exploit source, shellcode, Apple iBSS/IM4M files, forged tickets, copied upstream exploit code | Pins from `manifests/upstreams.json`; operator-supplied iBSS and IM4M only under `external/blobs/` | `out/loader/` payload set, hashes, run logs |
| `kernel/` | Kernel config fragments, patch series, build notes for the pinned A13 tree | A vendored kernel tree, Apple binaries, untracked build output | Pinned kernel commit; N104 device tree; public A13 config | `out/kernel/` image, DTB, config, hashes |
| `device-trees/` | N104 hardware facts, overlays, validation notes, per-unit calibration template | Extracted Apple device trees, serial numbers, MAC addresses, calibration blobs | Public N104 facts; operator-extracted data kept in `external/` | DT overlay source and build scripts; no private data |
| `hal-stubs/` | Fail-closed stub policy, service manifest, and source when implemented | Stubs that return success for missing hardware, GPU drivers, SEP services, or modem code | `manifest.json`; Android build rules | Stub package and an audit list |
| `scripts/` | Checks, build gate, host readiness, hashing, test helpers | Exploit tooling, downloaders for Apple firmware, commands that hide errors | Manifests and build trees | Exit codes and machine-readable reports |
| `build-drivers/` | One pinned build driver per stage | Unpinned downloads, forged inputs, commands that hide errors | Manifests and build trees | `out/<stage>/` payload and `SHA256SUMS` |
| `manifests/` | Machine-readable input and upstream pins | Real device identifiers, SHSH tickets, secrets | Upstream URLs, commits, sha256, license, role | Checks consumed by scripts |
| `docs/` | Plan, evidence labels, decisions, and open questions | Claims without a label for unverified local results | Public sources and lab findings | Reviewed design record |
| `lab/` | Lab rules, device register template, evidence format | Serial numbers, ECIDs, customer data | Device aliases and operator notes | Run records in `logs/` |
| `external/` | Local-only extracted inputs and upstream checkouts | Anything committed to git | Operator-supplied IPSW files, firmware, calibration | Files referenced by `manifests/blobs.json` |
| `out/` | Build products | Committed content | Kernel, loader payload, images | Hashes in `out/SHA256SUMS` |
| `logs/` | Run evidence | Committed content or unredacted personal data | Serial logs, `dmesg`, screenshots | Redacted reports |

## Content rules

1. **No Apple firmware in git.** This includes iBSS, iBoot, DeviceTree, trust cache, IM4M, SHSH, IPSW, sepOS, baseband firmware, Wi-Fi firmware, and calibration files. `external/` is ignored.
2. **No device secrets.** Do not commit ECID, serial numbers, MAC addresses, Wi-Fi credentials, SSH private keys, Apple account data, or SHSH blobs.
3. **No exploit code.** The repository may describe the external entry tool and link to it. It does not host, copy, or reimplement it.
4. **No large binaries.** Keep source and docs small. `verify_repo.py` rejects files over 1 MiB outside `external/`, `out/`, and `logs/`.
5. **No fake success.** HAL stubs return `UNSUPPORTED`. Build scripts fail when a pin, blob, or driver is missing.
6. **Pin, then patch.** Prefer a patch series on a pinned upstream over a full fork. Each patch has a one-line purpose and an upstream baseline.
7. **Label unverified work.** Use `UNVERIFIED` until a gate log shows a pass. Use `LOCAL` only after a lab run.
8. **One change at a time.** A run record lists changes from the previous run. Do not hide more than one variable in a result.

## File naming

| Kind | Pattern | Example |
|---|---|---|
| Kernel fragment | `<device>-<purpose>.fragment` | `n104-16k.fragment` |
| Patch | `NNNN-subsystem-summary.patch` | `0001-arm64-dts-apple-add-n104-touch.patch` |
| Device fact | `<device>/<topic>.md` | `n104/power.md` |
| Build driver | `build-drivers/<stage>.sh` | `build-drivers/kernel.sh` |
| Run log | `logs/<gate>-<YYYYMMDD>-<run-id>/` | `logs/G2-20270115-03/` |
| Artifact hash list | `out/<stage>/SHA256SUMS` | `out/kernel/SHA256SUMS` |

## Build driver contract

When a milestone has a working build, add `build-drivers/<stage>.sh` with:

- `set -euo pipefail`
- pinned upstream paths and commits from `manifests/upstreams.json`
- no network access unless the step is an explicit, pinned fetch
- a clean output directory under `out/<stage>/`
- a final `SHA256SUMS` file generated by `scripts/hash_tree.py`
- no secrets in command lines or logs

`scripts/build.sh <stage>` checks the repository, pins, and blob manifest before it calls the driver. For a dry run, it reports what is missing without building.

## Branch and review flow

- Keep one branch per milestone or per driver. Do not mix kernel, loader, and HAL changes in one review.
- A pull request states the gate it targets, the inputs used, the run count, and the failure classification.
- A milestone gate needs at least one reviewer who did not run the test, or the lab owner's sign-off for single-operator projects.
- Tag a gate only when its exit criteria in [03-milestones.md](03-milestones.md) are met.
- Do not rewrite or delete failed-run evidence. Add a diagnosis and link it.

## Current scaffold versus future content

The current tree is a plan scaffold plus two real build drivers. The checkers, manifests, `build-drivers/loader.sh`, and `build-drivers/kernel.sh` are real. The kernel initramfs script, bootargs, and initramfs builder are real; the kernel itself has not been built or booted. The device tree and HAL directories hold policy and placeholders. Other build drivers, patch series, and stub source appear only when their milestone starts. This is deliberate: a plan should not pretend to contain a working port.
