# Device register

Fill this in when the phone is connected. Use aliases only. **Never** write serial numbers, ECID, IMEI, MAC addresses, or Wi-Fi keys here or in any committed file.

## N104-01 (primary)

| Field | Value | Checked on |
|---|---|---|
| Alias | `N104-01` | |
| Product (expected `iPhone12,1`) | | |
| Board (expected `N104`, `apple,n104`) | | |
| SoC (expected A13 / `T8030`) | | |
| CPID (expected `0x8030`) | | |
| BDID (expected `0x04`) | | |
| Storage (expected 64 or 128 GB) | | |
| iOS version on the phone | | |
| Battery condition (visual, health if shown) | | |
| SIM removed / Apple ID signed out / Find My off / erased | | |
| Restore path tested | | |

If CPID or BDID differs, stop. The device is not the target.

## N104-02 (spare, optional)

Not planned at first. D-001 records the single-device risk acceptance. Add a row here only if a second N104 is acquired.
