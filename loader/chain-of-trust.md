# A13 handoff and trust record

This table describes the planned RAM chain. It is not a claim that Apple trusts it. The chain borrows entry and signed inputs; it does not become part of Apple's trust chain.

| Stage | Code | Anchor or verifier | Where it runs | Evidence to capture | If it fails |
|---|---|---|---|---|---|
| 1 | BootROM DFU | Apple BootROM; USB DFU; A12+ Boot Progress Register | On-chip ROM | `PWND:[usbliter8]` after external entry | DFU/cable/board fault; retry, then stop |
| 2 | External entry tool on RP2350 | Runs outside the phone; physical USB access; no SEP access | RP2350 board | Board firmware hash, LED/log state, attempt count | No `PWND`; check board RP2350 type, DFU steps, and cable |
| 3 | Patched iBSS | Apple-signed manifest (IM4M) checked in the boot chain; patch from pinned recipe | Phone RAM | iBSS hash, route version, IM4M hash and tags | "Device Tree image not valid" or recovery loop; check ticket and route |
| 4 | DeviceTree + trust cache + m1n1 | Loaded as the restore payload with the real IM4M | Phone RAM | Loaded DT hash, trust-cache hash, m1n1 commit, m1n1 banner | iBoot panic, no console, wrong board data |
| 5 | Linux | m1n1 handoff; pinned 16K kernel config, no PAC/BTI | Phone RAM | Page size, six CPUs, `apple,n104`, shell | Hang, panic, no USB serial |
| 6 | initramfs / GSI | Research image only | RAM or tmpfs `/data` | Root source, mounts, `adb`, frame logs | Boot loop, no display, storage write alarm |

## What is not in this chain

- **SEP:** separate core, separate ROM, separate signed sepOS. It is not used and not modified.
- **Baseband:** separate signed firmware. It is not initialized.
- **Persistent boot:** no stage is installed. A normal power-on returns to the signed Apple path.
- **XNU/PPL:** the research kernel is separate. It does not modify the iOS kernel or its protected pages.

## Trust statement

From Apple's point of view, the research image is untrusted code running because of a physical BootROM entry. From the lab's point of view, the chain is trusted only as far as its hashed inputs, reviewed upstream code, and logged runs justify. The SEP remains outside that trust boundary.

## Run checks

Before every run, confirm:

1. Device alias and board match the plan.
2. Input hashes match `manifests/blobs.json`.
3. External tool image hash matches the record.
4. Battery is in the safe charge range and the device is not hot.
5. Storage remains read-only; no disk-root or persistent `/data` option is enabled.
6. Stop rules and restore path are known to the operator.
