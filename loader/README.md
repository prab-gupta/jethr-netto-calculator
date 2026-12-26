# loader/ — boot path integration

This directory owns the **documented handoff** from the phone's DFU state to m1n1. It is not a bootloader source tree and it does not contain exploit code.

## Baseline

```text
DFU + external usbliter8 (RP2350)
  -> patched Apple iBSS (from a pinned user-supplied IPSW)
  -> valid Apple-signed IM4M + DeviceTree + empty trust cache
  -> m1n1 (loaded as the restore kernelcache)
  -> Linux
```

Public A13 projects keep Apple's iBSS in the chain and start their own code at m1n1. This project follows that decision. A new first-stage loader would need DRAM training, PMU voltages, cluster start, and early display work. That is unnecessary risk.

## Rules

- Do not place `usbliter8` source, firmware, shellcode, offsets, or patched Apple firmware in this directory.
- Do not commit iBSS, iBoot, IM4M, SHSH, DeviceTree, or trust cache files. Keep them under `external/blobs/` and register them in `manifests/blobs.json`.
- Record the external tool's source, commit, license status, and image SHA-256 in the run record.
- Use one pinned IPSW route at a time. Public examples use 16.4 / 20E247 and 18.6.2 / 22G100. Do not mix their inputs.
- A route is valid only if our N104 reaches m1n1 with a stable console. Public reports are not local evidence.

## Inputs

| Input | Origin | Committed? | Checked by |
|---|---|---|---|
| Patched iBSS | Built on the host from Apple's 18.6.2 / 22G100 files by the pinned Orchard recipe | No | `out/loader/SHA256SUMS` |
| IM4M | Orchard pinned chip manifest (`0x8015` for `0x8030`), or a saved `iPhone12,1` SHSH via `IM4M_FILE` / local `im4m` blob for the built payload | No | `out/loader/SHA256SUMS`; `manifests/blobs.json` for a local blob |
| DeviceTree | Built from Apple's 18.6.2 / 22G100 files | No | `out/loader/SHA256SUMS` |
| Trust cache | Built from Apple's 18.6.2 / 22G100 files (empty trust cache) | No | `out/loader/SHA256SUMS` |
| m1n1 | `m1n1-idevice.macho` from Orchard release `dev-20261225.2229` (m1n1 source `5d9b9a0`), passed to `--boot` with `--m1n1` | No binaries | Driver SHA-256, size, Mach-O check; `manifests/upstreams.json` |
| Linux and initramfs | Built in M3 | No binaries | `out/` hashes |
| External entry tool | Mirror or reviewed source, external to this repo | No | Run record and tool provenance note |

## M2 payload (pinned)

`build-drivers/loader.sh` is the pinned M2 driver (D-005). Its Orchard CLI, Orchard data, and m1n1 pins come from `build-drivers/boot-pins.sh`, shared with `build-drivers/kernel.sh`:

1. It runs the repository, pin, and blob checks.
2. It downloads the pinned `orchard v0.4.57` release binary (tools commit `64eead0`) and checks its SHA-256.
3. It fetches `OrchardLinux/orchard` at `b4ed403` into `out/loader/work/orchard-data`.
4. It downloads `m1n1-idevice.macho` from release `dev-20261225.2229` and checks its SHA-256, size, and 64-bit arm64 Mach-O header.
5. It runs `orchard fw build n104 --chain iboot` (with `--im4m` when `IM4M_FILE` or one local `im4m` blob in `manifests/blobs.json` is set).
6. It copies the 5 boot files to `out/loader/payload/` and writes `out/loader/SHA256SUMS` with `scripts/hash_tree.py`.

Expected files: `ibss.img4`, `ibss.raw`, `devicetree.img4`, `trustcache.img4`, `im4m.der`.

These files are Apple-derived and stay in `out/` (gitignored). Never commit them.

```bash
scripts/build.sh loader            # prepare and hash the M2 payload, no device access
build-drivers/loader.sh --check    # report pinned tool, data, and payload state, no network
build-drivers/loader.sh --boot     # device day: prepare, then start m1n1 on the attached N104
```

`--boot` runs `orchard run --boot ibss --bare --device n104 --m1n1 out/loader/work/tools/m1n1-idevice.macho`. The phone must be in pwned DFU mode, entered by the external `usbliter8` RP2350 board.

`orchard run` builds the ibss boot chain from the pinned data recipe and the pinned chip manifest. Its ibss path still looks up Orchard's newest dev build for the published `m1n1-idevice.macho`; the driver passes `--m1n1`, so the bytes sent are the pinned local Mach-O. `IM4M_FILE` and local `im4m` blobs apply to `out/loader/payload` only; `--boot` uses the pinned chip manifest.

## Status

- Chain design: `PUBLIC` reference, `UNVERIFIED` locally.
- Build driver: `build-drivers/loader.sh` present. Host check on 2026-12-26 built the 5 N104 boot files with the pinned Orchard CLI, data, and m1n1 Mach-O, no phone. Device boot is `UNVERIFIED`.
- See [chain-of-trust.md](chain-of-trust.md) and [docs/03-milestones.md](../docs/03-milestones.md).
