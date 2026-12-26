# M1 run record

Copy this template into `logs/G1-<YYYYMMDD>-<run-id>/record.md`. Do not commit raw logs, Apple firmware, SHSH blobs, or identifiers. Keep extracted files under `external/blobs/` and list them in `manifests/blobs.json`.

```text
Gate: G1
Date/time (start/end):
Operator:
Device alias: N104-01
Host: OS, kernel, architecture, host commit
Host doctor output: logs/.../host-doctor.txt
IPSW product / version / build:
IPSW source (URL or operator-supplied path):
ipsw tool version:
Saved SHSH source (operator-supplied, no ECID):

Extraction run 1 (UTC):
Extraction run 2 (UTC):
Extraction repeatable: yes / no / explained below

Inputs (path under external/blobs/, sha256, size_bytes):
- iBSS:
- DeviceTree:
- Trust cache (empty):
- IM4M (tags: rdtr / rtsc / rkrn):
- Other:

manifests/blobs.json updated: yes / no
python3 scripts/verify_blobs.py result: pass / fail
python3 scripts/verify_pins.py --require result: pass / fail
scripts/verify.sh result: pass / fail

Device identity (read-only):
- Product (expected iPhone12,1):
- Board (expected N104, apple,n104):
- CPID (expected 0x8030):
- BDID (expected 0x04):
- Storage (expected 64 or 128 GB):
- Matches target: yes / no (stop if no)

N104 device tree decoded read-only: yes / no
Hardware fact sheet updated: device-trees/n104/README.md (yes / no)

Early log path chosen: DCSD serial / framebuffer earlycon / both / none
Capture plan recorded: yes / no

No writes to the phone: yes / no (stop if no)
Stock iOS boots after session: yes / no / not tested
Stop rule triggered: no / yes (reason)

Result: pass / fail
Failure class: ipsw / im4m / device-identity / tool / host / unknown
Changes from previous run:
Next action:
```
