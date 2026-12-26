# M2 runbook — first handoff on N104 (device day)

Goal of M2: reach the m1n1 console on `N104-01` with the published A13 path. No Linux, no Android, no storage writes.

## Before you connect the phone

- [ ] Read D-001, D-002, D-003 in [docs/07-decisions.md](../docs/07-decisions.md).
- [ ] Phone is owned, clean (no SIM, Apple ID signed out, Find My off, erased), charge between 30 % and 80 %, and cool to the touch. Inspect the battery and screen.
- [ ] Restore path is ready (Mac or PC with Finder/iTunes, known-good Lightning cable).
- [ ] `N104-01` is added to [lab/device-register.md](device-register.md).
- [ ] RP2350 board is flashed with the matching UF2 from [loader/entry-tool.md](../loader/entry-tool.md); board type and SHA-256 are recorded.
- [ ] Host has Python 3, `git`, `curl`, and network for the pinned fetches (Orchard CLI release, Orchard data commit, pinned m1n1 Mach-O, Apple 18.6.2 / 22G100 byte ranges). M3 and later need `ipsw` 3.1.714, `irecovery`, `dtc`, Docker/Podman, and clang/Rust.
- [ ] Optional: a saved `iPhone12,1` SHSH blob whose IM4M has `rdtr`, `rtsc`, and `rkrn`. On the Orchard route the bundled chip manifest is the default (D-003 addendum). If you use your own, register the file in `manifests/blobs.json` with role `im4m`, or set `IM4M_FILE=/path/to/im4m`. This override applies to `out/loader/payload` only; `--boot` always uses orchard's pinned chip manifest.
- [ ] DCSD serial cable (if available) at 115200 8N1, or the framebuffer photo/log plan is set. Early failures without a serial cable are blind.
- [ ] Run `./scripts/build.sh loader` and save the output. `out/loader/SHA256SUMS` must exist. Then run `./scripts/verify.sh` and save the output.
- [ ] Create the evidence folder: `logs/G2-<YYYYMMDD>-<NN>/`.

## One reviewed command (pinned driver)

M2 uses the pinned driver from D-005:

```bash
scripts/build.sh loader            # host prep: build and hash the pinned payload, no device access
build-drivers/loader.sh --boot     # device day: wait for pwned DFU, start m1n1 alone
```

What the driver does: it checks pins and blobs, downloads the pinned Orchard CLI `v0.4.57` (tools `64eead0`, SHA-256 checked), Orchard data `b4ed403`, and m1n1 Mach-O `m1n1-idevice.macho` from `dev-20261225.2229` (SHA-256 checked); runs `orchard fw build n104 --chain iboot`; then runs `orchard run --boot ibss --bare --device n104 --m1n1 <pinned Mach-O>`. Orchard still looks up its newest dev build for the published `m1n1-idevice.macho`, but with `--m1n1` the bytes sent are the pinned local file. The boot set is: `usbliter8` → iOS 18.6.2 / 22G100 iBSS patched with the A12 anchor patcher → N104 DeviceTree, empty trust cache, IM4M → m1n1. See D-003 and D-005.

Reference recipes (do not mix):

- Primary: `OrchardLinux/orchard` @ `b4ed403` — `docs/bring-up/a13.md`, `devices/n104/device.toml`.
- Fallback (only if the Orchard route fails twice): `rzxvx/Project-Cascadia` @ `317cc32` — `devices/a13/docs/QUICKSTART.md`: `IM4M=/path/to/IM4M ./cascadia iphone11 inputs`, then `build`, `pack`, `boot`.

Do not add a new loader or patch of your own.

## Session sequence

1. Power the phone off. Keep it on a fire-safe surface with a smoke detector nearby.
2. Connect the flashed RP2350 board to the host, then put the phone in DFU mode on the board. Record each entry attempt.
3. Start the host-side boot: `build-drivers/loader.sh --boot`. It waits up to `ORCHARD_PWNED_DFU_SECONDS` (default 600 s) for a phone in pwned DFU mode (`usbliter8`).
4. Trigger and confirm the `PWND` marker. If it does not appear after 3 attempts, end the session and log it. Do not change the boot chain.
5. The driver sends the chain: patched iBSS, N104 DeviceTree, empty trust cache, m1n1 as the restore kernelcache, with the orchard pinned chip manifest. The m1n1 sent is the pinned local `m1n1-idevice.macho`; an IM4M override applies to `out/loader/payload` only.
6. Capture the stage markers and the full log up to the m1n1 banner. Stop here. Do not continue to Linux in M2. The orchard run log is in `~/.cache/orchard/logs/` on Linux and macOS.
7. Power the phone off. Disconnect the board. Power it on normally and confirm stock iOS boots.
8. Write `logs/G2-<YYYYMMDD>-<NN>/record.md` from [evidence-template.md](evidence-template.md). Redact ECID, serial numbers, and MAC addresses before sharing.

## Stop rules (from D-001)

- Battery reaches 45 °C, or the phone is unusually hot, smells, smokes, swells, or lifts at the screen: stop and disconnect.
- Charge falls below 30 % during the session: stop, recharge to 30-80 %, and log it.
- Any sign of a storage write, or the phone will not leave recovery/DFU: stop and restore stock iOS.
- Stock iOS does not boot after power-cycling without the board: stop and restore stock iOS.
- Two cold-start sessions in a row fail at the same stage: stop the campaign and write the finding.
- Entry tool will not produce `PWND` after 3 attempts in a session: end the session and log it.

## M2 pass condition (gate G2)

10 cold-start sessions attempted; at least 8 reach the m1n1 console; every attempt logged; one complete log shows `PWND`, the iBSS stage, and the m1n1 banner; the payload hashes match `out/loader/SHA256SUMS` and any local `manifests/blobs.json` entries; no NVMe write; stock iOS boots after each session.
