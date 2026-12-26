# lab/ — device safety, setup, and evidence

This directory holds lab rules and record templates. It does not hold device identifiers or raw logs.

## Safety rules

1. **Ownership:** Test only devices you own or have written permission to test. Do not use Activation Lock bypass or account recovery.
2. **Clean device:** Remove the SIM. Sign out of the Apple ID. Turn off Find My. Erase the device. Do not use a primary phone.
3. **Battery:** Inspect for swelling, screen lifting, or damage. Remove a damaged device from service. Use a fire-safe surface. Keep a smoke detector nearby. Do not charge unattended.
4. **Charge range:** Start runs at 30–80% charge. At 100% on cable, public work reports an overcharge warning and charge stop. Do not leave the device on cable for days.
5. **Temperature:** Working stop limit is 45 °C battery temperature. Confirm with the lab owner before M2. Stop on unusual heat, odor, or smoke.
6. **Storage:** M1 to M4B baseline runs use RAM and read-only NVMe. Do not give the internal disk to Linux. Do not write Android `/data` to raw disk.
7. **SEP and modem:** Do not attempt SEP access, modem initialization, or Apple service use. These are out of scope.
8. **Network:** Use an isolated Wi-Fi network. Do not put personal accounts or production credentials on a research device.
9. **Identifiers:** Use device aliases. Do not put ECID, serial numbers, MAC addresses, or Wi-Fi credentials in shared records.
10. **Stop rules:** Follow the global stop rules in [docs/03-milestones.md](../docs/03-milestones.md).

## Before a run

- [ ] Device alias and board confirmed (N104, CPID `0x8030`, BDID `0x04`).
- [ ] Battery condition checked; charge between 30% and 80%.
- [ ] Restore computer and cable available.
- [ ] Host doctor output and git commit recorded.
- [ ] Inputs match `manifests/blobs.json`.
- [ ] Entry tool image hash matches the run record.
- [ ] Storage stays read-only; RAM root only.
- [ ] Lab temperature, runtime, and reset limits written in the run record.

## During a run

- Keep the device supervised.
- Count every entry attempt.
- Capture the earliest available log: DCSD serial, framebuffer photo/log, or USB serial.
- Stop at the first sign of a stop condition. Do not "try once more" after a thermal, battery, or storage warning.

## After a run

- Record result, stage reached, duration, attempt count, and maximum temperature.
- Save logs under `logs/<gate>-<date>-<run-id>/` (gitignored).
- Redact identifiers before sharing.
- Power-cycle without the board and confirm stock iOS boots normally.
- Record whether any storage or state change is suspected. If yes, stop and restore.

## Files

- [evidence-template.md](evidence-template.md) — run record format.
- [m1-record-template.md](m1-record-template.md) — M1 host-input record format.

See [docs/06-open-questions-and-lab.md](../docs/06-open-questions-and-lab.md) for the full hardware and software list.
