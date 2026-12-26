# M2 runbook — first handoff on N104 (device day)

Goal of M2: reach the m1n1 console on `N104-01` with the published A13 path. No Linux, no Android, no storage writes.

## Before you connect the phone

- [ ] Read D-001, D-002, D-003 in [docs/07-decisions.md](../docs/07-decisions.md).
- [ ] Phone is owned, clean (no SIM, Apple ID signed out, Find My off, erased), charge between 30 % and 80 %, and cool to the touch. Inspect the battery and screen.
- [ ] Restore path is ready (Mac or PC with Finder/iTunes, known-good Lightning cable).
- [ ] `N104-01` is added to [lab/device-register.md](device-register.md).
- [ ] RP2350 board is flashed with the matching UF2 from [loader/entry-tool.md](../loader/entry-tool.md); board type and SHA-256 are recorded.
- [ ] Host has the tools from the pinned recipe: `ipsw` 3.1.714, `irecovery`, `dtc`, plus Docker/Podman and clang/Rust for later stages.
- [ ] Operator-supplied inputs are ready: the `iPhone12,1` 18.6.2 / 22G100 IPSW and a saved `iPhone12,1` SHSH blob whose IM4M has `rdtr`, `rtsc`, and `rkrn`.
- [ ] DCSD serial cable (if available) at 115200 8N1, or the framebuffer photo/log plan is set. Early failures without a serial cable are blind.
- [ ] Run `./scripts/verify.sh` and save the output.
- [ ] Create the evidence folder: `logs/G2-<YYYYMMDD>-<NN>/`.

## Follow the pinned upstream recipe

Route: `usbliter8` → iOS 18.6.2 / 22G100 iBSS patched with the A12 anchor patcher → m1n1, loaded with the real IM4M, DeviceTree, and empty trust cache. See D-003.

- Primary: `OrchardLinux/orchard` @ `b4ed403` — `docs/bring-up/a13.md` and its `orchard` boot tools (`routes.toml` `boot.ibss`). Pinned in `manifests/upstreams.json`.
- Fallback: `rzxvx/Project-Cascadia` @ `317cc32` — `devices/a13/docs/QUICKSTART.md`. The short form there is `IM4M=/path/to/IM4M ./cascadia iphone11 inputs`, then `build`, `pack`, `boot` with the phone in DFU and the board connected.

Do not mix inputs from the two routes. Do not add a new loader or patch of your own.

## Session sequence

1. Power the phone off. Keep it on a fire-safe surface with a smoke detector nearby.
2. Start the host-side boot command (pinned recipe) and enter DFU when it asks.
3. Connect the RP2350 board with the short Lightning-to-USB-A cable. Record each entry attempt.
4. Confirm the `PWND` marker. If it does not appear, re-check DFU steps, board type (RP2350), and cable. Do not change the boot chain.
5. Load the chain: patched iBSS, N104 DeviceTree, empty trust cache, m1n1 as the restore kernelcache, with the real IM4M.
6. Capture the stage markers and the full log up to the m1n1 banner. Stop here. Do not continue to Linux in M2.
7. Power the phone off. Disconnect the board. Power it on normally and confirm stock iOS boots.
8. Write `logs/G2-<YYYYMMDD>-<NN>/record.md` from [evidence-template.md](evidence-template.md). Redact ECID, serial numbers, and MAC addresses before sharing.

## Stop rules (from D-001)

- Battery reaches 45 °C, or the phone is unusually hot, smells, smokes, swells, or lifts at the screen: stop and disconnect.
- Any sign of a storage write, or the phone will not leave recovery/DFU: stop and restore stock iOS.
- Two cold-start sessions in a row fail at the same stage: stop the campaign and write the finding.
- Entry tool will not produce `PWND` after 3 attempts in a session: end the session and log it.

## M2 pass condition (gate G2)

10 cold-start sessions attempted; at least 8 reach the m1n1 console; every attempt logged; one complete log shows `PWND`, the iBSS stage, and the m1n1 banner; all input hashes match `manifests/blobs.json`; no NVMe write; stock iOS boots after each session.
