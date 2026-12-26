# M3A runbook — pinned Linux build and device day (N104)

Goal of M3A: boot the pinned `OrchardLinux/linux` 7.4.0 kernel on `N104-01` to a USB serial shell with 16K pages, six CPUs, and a RAM root. Complete a 30-minute soak. No Android, no writable NVMe, no storage writes.

Gate criteria are in [docs/03-milestones.md](../docs/03-milestones.md), M3A. Pins and driver rules are in [docs/07-decisions.md](../docs/07-decisions.md), D-001, D-003, D-005, and D-006. Device results stay `UNVERIFIED` until a passing run record exists.

## Before device day

- [ ] G2 passed: M2 reached the m1n1 console on `N104-01`. Do not start M3A device runs before G2 passes.
- [ ] Read D-001, D-003, D-005, and D-006 in [docs/07-decisions.md](../docs/07-decisions.md).
- [ ] Phone is owned, clean (no SIM, Apple ID signed out, Find My off, erased), charge between 30 % and 80 %, and cool to the touch. Inspect the battery and screen.
- [ ] Restore path is ready (Mac or PC with Finder/iTunes, known-good Lightning cable).
- [ ] `N104-01` is added to [lab/device-register.md](device-register.md).
- [ ] RP2350 board is flashed with the matching UF2 from [loader/entry-tool.md](../loader/entry-tool.md); board type and SHA-256 are recorded.
- [ ] Build host has Podman or Docker (usable), Python 3, `git`, `curl`, `tar`, `sha256sum`, at least 8 GiB free disk, and network for the pinned fetches. Host clang, `dtc`, and a cross compiler are not needed: they run in the pinned clang-19 container. On device day, `build-drivers/kernel.sh --boot` needs Python 3, `git`, `curl`, `sha256sum`, and network once for the pinned Orchard CLI, Orchard data, and m1n1 Mach-O if they are not yet in `out/kernel-work/`; it needs no container engine. Record `./scripts/host-doctor.sh` output and the git commit in the evidence folder.
- [ ] DCSD serial cable (if available) at 115200 8N1, or the framebuffer photo plan is set. Without DCSD, early kernel output is on the panel only (`earlycon=applefb`, `console=tty0`); USB serial starts when init sets up the gadget.
- [ ] Create the evidence folder: `logs/G3A-<YYYYMMDD>-<NN>/`.
- [ ] Run `./scripts/verify.sh` and save the output in the evidence folder.

At battery 45 °C or on unusual heat, odor, smoke, swelling, or a lifted screen, stop and disconnect.

## Build steps (host only, no device)

1. Run `./scripts/build.sh kernel --dry-run` and check that pins and blobs pass.
2. Run `./scripts/build.sh kernel`. It uses the pinned driver `build-drivers/kernel.sh` (D-006):
   - It needs Podman or Docker. Without an engine it exits 2 before any network fetch. Stop, install a working engine on the build host, and retry. Do not build the kernel by hand outside the driver.
   - It builds the toolchain image `a13-kernel-toolchain:b4ed403` from pinned Orchard data `b4ed403` (Debian bookworm, clang-19), requires `clang version 19.`, and checks `ld.lld-19`, `make`, `dtc`, and `bc`.
   - It fetches and checks: `OrchardLinux/linux` commit `a5ff1e5` (7.4.0), `orchard_apple16k_defconfig` (SHA-256 `70b478d2…`), `t8030-n104.dts` (compatible `apple,n104`), and `components/boot/busybox` from Orchard `tool-components.tar.gz` of `dev-20261225.2229` (SHA-256 checked, static AArch64, 64 KiB aligned).
   - It builds with Orchard's make lines (`LLVM=-19 ARCH=arm64`, `LOCALVERSION="-orchard-apple-16k"`, `DTC_FLAGS=-@`, targets `Image.gz dtbs`), checks the required `.config` options, packs the deterministic initramfs, and writes `out/kernel/`.
   - It exits 2 on a pin mismatch, hash mismatch, failed config check, or failed output check. Do not edit a hash or skip a check to get past it.
3. Check the outputs and save the records:
   ```bash
   cat out/kernel/SHA256SUMS
   cat out/kernel/build-info.txt
   cp out/kernel/SHA256SUMS out/kernel/build-info.txt logs/G3A-<YYYYMMDD>-<NN>/
   ```
   `out/kernel/` must contain `Image`, `t8030-n104.dtb`, `config.gz`, `initramfs.cpio.gz`, `bootargs.txt`, `SHA256SUMS`, and `build-info.txt`. Record the toolchain image ID and compiler string from `build-info.txt`.
4. Make a second clean build and compare the hashes:
   ```bash
   cp out/kernel/SHA256SUMS logs/G3A-<YYYYMMDD>-<NN>/build-a.SHA256SUMS
   rm -rf out/kernel out/kernel-work
   ./scripts/build.sh kernel
   diff -u logs/G3A-<YYYYMMDD>-<NN>/build-a.SHA256SUMS out/kernel/SHA256SUMS
   ```
   `t8030-n104.dtb`, `config.gz`, `initramfs.cpio.gz`, and `bootargs.txt` must match. If `Image` differs, find the cause and record it (for example an embedded build timestamp or a changed image ID). Do not hide a difference (docs/05-reproducibility.md, section 5).
5. `build-drivers/kernel.sh --boot` fetches and checks its own pinned boot tools the first time it runs on the device-day host: the Orchard CLI `v0.4.57` (`out/kernel-work/tools/orchard`, host asset SHA-256 and version text checked), Orchard data `b4ed403` (`out/kernel-work/orchard-data`), and the m1n1 Mach-O `m1n1-idevice.macho` from `dev-20261225.2229` (`out/kernel-work/tools/m1n1-idevice.macho`, SHA-256, size, and Mach-O header checked). It needs network once for these fetches. No separate loader step is needed for M3A, but G2 (M2) must already be passed.

## Device-day handoff command

Use one reviewed command from the repository root on the build host, with the phone in pwned DFU mode (same `usbliter8` board setup as M2):

```bash
build-drivers/kernel.sh --boot
```

What it does:

- It runs the static checks, then verifies `out/kernel/` against `out/kernel/SHA256SUMS` and the current pins. It checks the build-info pins, the DTB FDT magic and `apple,n104` string, and that `out/kernel/bootargs.txt` matches `kernel/bootargs.txt`. If anything is missing or stale, it exits 2 and tells you to run `scripts/build.sh kernel`. It never boots an unverified payload.
- It fetches or checks the pinned Orchard CLI `v0.4.57`, Orchard data `b4ed403`, and m1n1 Mach-O (see build step 5). It needs no container engine.
- It uses the same M2 route: `usbliter8` pwned DFU → patched iOS 18.6.2 / 22G100 iBSS → m1n1 with Orchard's pinned chip manifest (D-003, D-005).
- It gives m1n1 the built `Image`, the `t8030-n104.dtb` device tree, the initramfs, and the bootargs line from `out/kernel/bootargs.txt` (`console=tty0 loglevel=7 rdinit=/init earlycon=applefb cpufreq.off=1`).
- It does not add `--bare` or `--firmware`; this stage adds no peripheral firmware to the initramfs.
- Orchard waits for pwned DFU mode up to `ORCHARD_PWNED_DFU_SECONDS` (default 600 s). Its device work has a default `--timeout` of 300 s.
- Exit codes: 2 means a blocked check (missing or stale output, pin or hash mismatch, unsupported host) before any device access. A non-zero Orchard exit is passed through: 10 = unsupported/USB, 3 = no device, 5 = device not in pwned DFU in time. Orchard run logs go to `out/kernel-work/cache/logs/` and `~/.cache/orchard/logs/`.
- Record the command, the commit, `out/kernel/SHA256SUMS`, the m1n1 SHA-256, and the Orchard CLI version text in the run record. Do not run `orchard run` by hand.

## Session sequence

1. Power the phone off. Keep it on a fire-safe surface with a smoke detector nearby.
2. Connect the flashed RP2350 board to the host, then put the phone in DFU mode on the board. Record each entry attempt.
3. Start the handoff command and capture its output:
   ```bash
   build-drivers/kernel.sh --boot 2>&1 | tee logs/G3A-<YYYYMMDD>-<NN>/session-NN-handoff.log
   ```
   Record the exit status of `build-drivers/kernel.sh` (in bash, use `${PIPESTATUS[0]}`, or run `set -o pipefail` first).
4. Trigger and confirm the `PWND` marker. A session may use up to 3 `usbliter8` entry attempts. If `PWND` does not appear after 3 attempts, end the session and log it.
5. After the upload, the phone's ACM gadget (USB ID `1d6b:0104`, serial name `a13-m3a`) should appear as a host serial port `/dev/ttyACM*`. Find it with `ls /dev/ttyACM*` or `dmesg`. Open it and capture the log:
   ```bash
   picocom -b 115200 /dev/ttyACM0 | tee logs/G3A-<YYYYMMDD>-<NN>/session-NN-serial.log
   ```
   If `picocom` is not installed, use `screen /dev/ttyACM0 115200` or `tio` and save the full log. If the port is missing, check that your user can read it (for example group `dialout`) and check `lsusb` for the gadget.
6. The init script prints `M3A initramfs ready: ...` on the shell. Record the time from the m1n1 handoff to the first shell prompt. It must be 120 s or less.
7. Run these checks in the shell and record the output in the serial log:
   ```sh
   uname -a
   uname -r
   grep -m 1 KernelPageSize /proc/self/smaps
   grep -c '^processor' /proc/cpuinfo
   cat /proc/device-tree/model; echo
   cat /proc/device-tree/compatible; echo
   cat /proc/mounts
   ls /sys/block
   cat /proc/sys/kernel/modprobe
   ls -l /dev/ttyGS0 /sys/class/udc/
   cat /sys/class/udc/*/state
   ls /sys/class/power_supply/
   ```
   Expected values:

   | Check | Expected |
   |---|---|
   | `uname -r` | `7.4.0-orchard-apple-16k` (kernel release with `-orchard-apple-16k`) |
   | `KernelPageSize` | `16 kB` |
   | processor count | `6` |
   | device tree model | `Apple iPhone 11` |
   | device tree compatible | includes `apple,n104` (listed with `apple,t8030`) |
   | root and mounts | initramfs root (`rootfs`), no NVMe mount |
   | `/sys/block` | record every block device; `nvme*` may be present, do not mount it |
   | `/proc/sys/kernel/modprobe` | `/bin/false` (module autoload is off) |
   | UDC state | `configured` |
   | power supply nodes | record names; read `capacity` and `temp` if present |

8. Read battery and temperature data if the kernel exposes it:
   ```sh
   cat /sys/class/power_supply/*/capacity 2>/dev/null
   cat /sys/class/power_supply/*/temp 2>/dev/null
   ```
   Record the units (the kernel `temp` value is usually in tenths of a degree Celsius). If no power supply node exists, mark battery data `UNVERIFIED` from this path, use the external thermal probe, and keep the 45 °C stop rule.
9. Run the 30-minute soak. Start a RAM-only logger in the shell:
   ```sh
   ( while :; do echo "soak $(date) $(cat /proc/uptime) $(cat /sys/class/power_supply/*/temp 2>/dev/null)"; sleep 60; done ) > /tmp/soak.log 2>&1 &
   ```
   Record the start time. Keep the serial capture and host connection running. Check the phone and the temperature at least every 5 minutes. Record every USB disconnect/reconnect. At the end, print the log to the serial capture:
   ```sh
   cat /tmp/soak.log
   date; uptime
   ```
   The soak passes only if it runs 30 minutes with no panic, no watchdog reset, and no USB reconnect storm, and no stop threshold is crossed.
10. End the session. Stop the serial capture (for `picocom`: Ctrl-A then Ctrl-X), power off the phone, disconnect the RP2350 board, then power on the phone normally and confirm that stock iOS boots.
11. Write `logs/G3A-<YYYYMMDD>-<NN>/record.md` from [evidence-template.md](evidence-template.md). Add: Gate `G3A`; kernel commit and pins; `out/kernel/SHA256SUMS` contents; toolchain image ID and compiler string from `build-info.txt`; bootargs; time to shell; page size; CPU count; device tree model and compatible; soak start/end and result; maximum temperature and charge before/after; USB reconnects; stock iOS result. Redact ECID, serial numbers, and MAC addresses before sharing.

## Stop rules (from D-001)

- Battery reaches 45 °C, or the phone is unusually hot, smells, smokes, swells, or lifts at the screen: stop and disconnect.
- Charge falls below 30 % during the session: stop, recharge to 30-80 %, and log it.
- Any sign of a storage write, or the phone will not leave recovery/DFU: stop and restore stock iOS.
- USB reconnect storm during the soak: stop the session and log it.
- Two cold-start sessions in a row fail at the same stage: stop the campaign and write the finding.
- Entry tool will not produce `PWND` after 3 attempts in a session: end the session and log it.
- After each session, power-cycle without the board and confirm that stock iOS boots.

## Failure responses

| Observation | Response |
|---|---|
| `kernel.sh --boot` exits 2 before the device exchange | Read the error: missing or stale `out/kernel/` output, pin or hash mismatch, or unsupported host. Fix the cause (rebuild with `scripts/build.sh kernel` if the outputs are stale). Do not bypass the check or run `orchard` by hand. |
| `kernel.sh --boot` exits with status 10 (unsupported/USB), 3 (no device), or 5 (device not in pwned DFU in time) | Treat as an entry or USB failure. Re-enter DFU, check board and cable, and retry within the 3-attempt limit. Do not change the kernel or the boot chain. |
| No `/dev/ttyACM*` and the serial line says `usb: ACM gadget setup failed; console shell only` | The gadget or UDC setup failed in the kernel. Capture a DCSD log or a photo of the panel (`earlycon=applefb`, `console=tty0`), power-cycle, and log it. Do not touch storage. |
| No shell 120 s after the m1n1 handoff | Count a failed session. Get the Orchard run log (`out/kernel-work/cache/logs/` or `~/.cache/orchard/logs/`) and a DCSD or framebuffer log if possible. Compare with the pinned m1n1/kernel pair. |
| Orchard reports the upload is too large, or iBoot rejects the kernel upload | Stop the session and record it. A proxy upload needs a reviewed driver change first; do not run `orchard` by hand. |
| Shell up, but `KernelPageSize` is not 16 kB or CPU count is not 6 | Fail the session. Check `config.gz` and the DTB source from the pinned build; do not flip config options by hand. |
| A process crashes with an alignment error | Use only 16K-compatible binaries. The initramfs holds only the pinned static BusyBox (64 KiB `PT_LOAD` alignment). Do not add 4K tools. |
| `cpufreq` error spam | The bootargs set `cpufreq.off=1`; record the log and clock values. Do not add a frequency-scaling change in M3A. |
| Reboot or watchdog reset during the soak | Stop the session. Save the logs and inspect them. Do not disable the watchdog. |
| USB disconnects and reconnects repeatedly during the soak | Count a USB reconnect storm and fail the session (G3A). Do not use suspend. Record the log. |
| An NVMe device appears writable | Do not mount it. Stop and fix the write gate before any further run. |
| Phone will not leave recovery or DFU | Stop. Restore stock iOS with the operator's restore path. |

## M3A pass condition (gate G3A)

From [docs/03-milestones.md](../docs/03-milestones.md):

- 10 cold-start sessions reach a USB serial shell within 120 seconds of the m1n1 handoff. Up to 3 entry attempts per session are allowed; log every attempt.
- The target reports a 16384-byte page size and six CPUs, and the device tree reports `apple,n104`.
- The root is an initramfs. No NVMe block device is written. Any NVMe device that is present is read-only.
- A 30-minute shell soak completes without a panic, watchdog reset, or USB reconnect storm. No stop threshold is crossed.
- One complete serial log exists for a passing run, and no run touched persistent storage.
- After a session, a normal power-on boots stock iOS.
