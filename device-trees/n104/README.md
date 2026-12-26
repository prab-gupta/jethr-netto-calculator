# N104 target notes

## Identity to confirm on the lab unit

- Product: `iPhone12,1`
- Board: `N104`, compatible `apple,n104`
- SoC: Apple A13 (`T8030`)
- DFU: CPID `0x8030`, BDID `0x04`
- Storage: 64 GB or 128 GB; record the alias, not the serial number
- RAM: 4 GB

If CPID or BDID differs, stop. Do not use another board's device tree.

## Boot and display

- The public A13 path boots Linux with 16K pages and no PAC/BTI.
- The display path is `simpledrm` on the framebuffer left by iBoot. The public framebuffer size is 828 × 1792.
- The public DWI backlight path is reported by OrchardLinux. Confirm brightness control on this unit before M4.
- No native KMS display driver and no GPU driver are in scope.

## Input

- Touch runs through an SPI HID path. Firmware comes from the operator's own iOS image and must match the panel personality.
- Calibrate per phone. Keep calibration local; do not commit it.
- Cascadia reports polled touch in its current path. Interrupt behavior is an open question (`UNVERIFIED`).

## Network and storage

- Wi-Fi/Bluetooth use the BCM4378 module on PCIe. Keep L1 ASPM off if the pinned upstream requires it.
- Extract Wi-Fi/BT firmware and calibration locally. Do not redistribute.
- NVMe is read-only in the baseline. Android `/data` is tmpfs. No raw-disk Android data in this plan.

## Power and safety

- Use the SMC for poweroff/reboot.
- Log battery, charger, and temperature data each run.
- CPU frequency scaling stays off in the baseline.
- Do not use suspend in gate runs.
- Stop at the lab temperature limit. Working estimate: 45 °C battery temperature; confirm before M2.
- At 100% charge on cable, public work reports an overcharge warning and charge stop. Do not leave the device on cable for days.

## Validation checklist

- [ ] CPID and BDID match.
- [ ] Device tree reports `apple,n104`.
- [ ] Kernel reports 16384-byte pages and six CPUs.
- [ ] Framebuffer geometry and color order match the four-corner test pattern.
- [ ] 100 touches map within 20 pixels after calibration.
- [ ] `/data` is tmpfs and no NVMe write occurs.
- [ ] Temperature and charging stay within the lab limits for the full soak.
