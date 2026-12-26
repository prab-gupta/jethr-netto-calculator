# External entry tool — usbliter8 provenance record

`usbliter8` is an **external tool**. It is not part of this repository and must never be committed here. This file records what was used and how it is checked.

## Source record (checked 2026-12-26)

| Field | Value |
|---|---|
| Mirror | `https://github.com/JoshAtticus/usbliter8` |
| Branch / commit | `main` @ `479dbbf4ad80e4a454e0779d1b4d1ec5eb0d7bd5` (2026-07-25) |
| Release | `rp2350` (2026-07-24) |
| Other mirror checked | `Elcomsoft/usbliter8` main @ `ec9b02431d5287373dd4ed9e0bf3c769a8d3360f`, release 1.3 (2026-08-05), Waveshare RP2350 USB-A only |
| License | None in either mirror. Owner accepted personal use (D-002 in `docs/07-decisions.md`). Do not redistribute. |
| Legal note on record | The Apple Wiki records a US court preliminary injunction of 21 July 2026 that orders Paradigm Shift to remove the public write-up, source, and references. Approval for M2 is an owner decision (D-002), not a legal clearance. |
| Local copy | `external/usbliter8/rp2350/` (gitignored) |

## RP2350 board images (release `rp2350`)

SHA-256 of each release asset, downloaded and hashed on 2026-12-26:

| Board | File | Size (bytes) | SHA-256 |
|---|---|---|---|
| Raspberry Pi Pico 2 | `usbliter8.pico2.uf2` | 110592 | `e77453c831ac74a2af5e7c246b2bea7cf8238955a84c18b09e23ee45557f50e6` |
| Pimoroni TINY2350 | `usbliter8.pimoroni_tiny2350.uf2` | 110592 | `afb2f7a6e1bfe2548ee8950f6dd3a92b70e9fcdc6bb6c2a6d457a03dbc444129` |
| Waveshare RP2350 USB-A | `usbliter8.waveshare_rp2350_usb_a.uf2` | 111616 | `b8bf06ee3a26f51913574d048ebe22a6dfb736096a43e786c371f0659039ee16` |
| Waveshare RP2350 Zero | `usbliter8.waveshare_rp2350_zero.uf2` | 111616 | `1ccbd34ef518266536da6803efd5caae01d1608c51d1dbcb05ff1ef6fb29039b` |

Download URL pattern: `https://github.com/JoshAtticus/usbliter8/releases/download/rp2350/<file>`.

RP2040 boards do not work on A13. Do not flash an RP2040 image.

## Use rules

- Record the board type and the UF2 SHA-256 in the run record before each session.
- Hash the local UF2 again before flashing: `sha256sum external/usbliter8/rp2350/<file>`.
- Use a short Lightning-to-USB-A cable for the entry. Do not use a USB-C cable.
- Never copy the tool, its source, or its firmware into git. `scripts/verify_repo.py` rejects `*.uf2` in tracked paths.
- Count every entry attempt. Up to 3 attempts per session; stop after two cold-start sessions fail in a row.

## Flashing

1. Put the board in boot mode (hold BOOTSEL while plugging it in). It appears as a mass-storage device.
2. Copy the matching `.uf2` file to that drive, or use `picotool load <file>`.
3. Replug the board. The LED state is recorded in the upstream README.

See [m2-runbook.md](../lab/m2-runbook.md) for the session sequence.
