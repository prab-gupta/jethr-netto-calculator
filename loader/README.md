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
| Patched iBSS | User-supplied pinned IPSW, patched by the pinned public recipe | No | `manifests/blobs.json` and run log |
| IM4M | User's saved SHSH for any `iPhone12,1` | No | `manifests/blobs.json`; iBoot also checks it |
| DeviceTree | Pinned IPSW | No | Blob manifest |
| Trust cache | Pinned IPSW; empty trust cache in the public route | No | Blob manifest |
| m1n1 | Pinned upstream source, built locally | No binaries | `manifests/upstreams.json` |
| Linux and initramfs | Built in M3 | No binaries | `out/` hashes |
| External entry tool | Mirror or reviewed source, external to this repo | No | Run record and tool provenance note |

## Status

- Chain design: `PUBLIC` reference, `UNVERIFIED` locally.
- Build driver: not present. `scripts/build.sh loader` fails closed until a pinned driver is added.
- See [chain-of-trust.md](chain-of-trust.md) and [docs/03-milestones.md](../docs/03-milestones.md).
