# device-trees/ — N104 hardware facts and overlays

This directory holds **our** documentation of N104 hardware facts, device-tree overlays, and validation notes. It does not hold Apple's extracted device tree.

## Rules

- Use the pinned upstream N104 device tree as the base. Prefer an overlay or a small patch over a full local copy.
- Do not commit a device tree extracted from a phone. It can contain device-specific data. Keep extracted trees in `external/blobs/`.
- Do not commit calibration, MAC addresses, serial numbers, or per-device keys.
- Mark every per-unit value as local. Panel personality, touch calibration, Wi-Fi calibration, and storage size can differ by unit.
- Record the upstream commit and the test that proves each change.

## N104 target facts

These facts come from public A13 device records. Confirm each on the lab unit before relying on it.

| Item | Public value | Local status |
|---|---|---|
| Product | iPhone 11, `iPhone12,1`, `apple,n104` | `UNVERIFIED` on our unit |
| SoC | Apple A13, T8030 | `UNVERIFIED` |
| DFU IDs | CPID `0x8030`, BDID `0x04` | `UNVERIFIED` |
| Display | 828 × 1792 framebuffer, `simpledrm`; DWI backlight path reported | `UNVERIFIED` |
| Touch | SPI HID path; per-panel firmware and calibration | `UNVERIFIED` |
| Wi-Fi / Bluetooth | BCM4378 on PCIe port 2; firmware and calibration from the operator's image | `UNVERIFIED` |
| Storage | NVMe; read-only baseline; Linux write gate only for a separately owned namespace | `UNVERIFIED` |
| Power | SMC through RTKit; battery, charger, buttons, backlight, Wi-Fi rails | `UNVERIFIED` |
| Cellular | Modem not supported; out of scope | `NO-GO` |
| GPU / camera / internal audio | No driver; stubs return `UNSUPPORTED` | `NO-GO` for this plan |

## Files

- `n104/README.md` — target notes and validation checklist.
- Overlays and patch files are added when M3B starts.

## Status

The directory currently contains documentation only. No DTB has been built or validated on our unit. See [docs/03-milestones.md](../docs/03-milestones.md), M1 and M3B.
