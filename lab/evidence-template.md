# Run record

Copy this template into `logs/<gate>-<YYYYMMDD>-<run-id>/record.md`. Do not commit raw logs or identifiers.

```text
Gate: G2
Date/time (start/end):
Operator:
Device alias: N104-01
Board / CPID / BDID: N104 / 0x8030 / 0x04
Host: OS, kernel, architecture, host commit
Host doctor output: logs/.../host-doctor.txt
Input manifest hash:
iBSS sha256:
DeviceTree sha256:
Trust cache sha256:
IM4M sha256 and tags:
m1n1 commit:
External tool image sha256:
Build driver commit:
Run mode: RAM root / tmpfs data / read-only NVMe

Charge before:            %
Battery temperature before: °C
Charge after:             %
Battery temperature after:  °C
Max observed temperature:   °C
Stop threshold:             °C

Entry attempts:
Stage reached:
Time from handoff to shell:
Result: pass / fail
Failure class: entry-tool / DFU-cable / input-manifest / handoff / kernel / display / input / USB / Android / power / unknown

Evidence files:
- serial.log (redacted)
- framebuffer-checksum.txt
- touch-events.log
- SurfaceFlinger.txt
- photos (no serial numbers)

Changes from previous run:
Next action:
Stock iOS boot after session: yes / no / not tested
Any suspected storage write: no / yes (stop)
Stop rule triggered: no / yes (reason)
```
