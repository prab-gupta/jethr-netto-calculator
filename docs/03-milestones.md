# 03 — Phased milestone plan

The plan is staged so that a failure stays cheap. Host work comes first. Each device step needs evidence from the previous step. Device runs are tethered and RAM-based until the end.

## Gate summary

| Gate | Milestone | Pass condition | If it fails |
|---|---|---|---|
| G0 | M0 Guardrails | Scope, ownership, safety, and entry-tool status recorded | Do not touch a device |
| G1 | M1 Host harness | Inputs, hashes, pins, tool checks, and evidence path work | Stay on the host; do not boot the research chain |
| G2 | M2 Handoff | Published RAM chain reaches m1n1 console on our N104 | Diagnose inside the published path; after two cycles, stop and report |
| G3A | M3A Serial Linux | Shell over USB serial, 16K pages, 30-minute soak | Fix config/DT/gadget; do not start Android |
| G3B | M3B Display and input | Framebuffer console, touch, USB network, 20-minute soak | Stay on Linux; do not start Android |
| G4 | M4A + M4B Android | CPU test pattern, then launcher on panel with SwANGLE | Report the highest working stage; do not claim a ROM |

## Global stop rules

Stop all device work and write a short report when any of these occurs:

- The battery swells, the device is unusually hot, smoke or odor appears, or the battery temperature reaches the lab limit. The working limit is **45 °C**, confirmed with the lab owner before M2.
- Any write to an Apple firmware, calibration, syscfg, or iOS data area is suspected.
- The device enters an unrecoverable recovery or DFU loop after a change that is not understood.
- More than two cold-start sessions in a row fail at the same stage, and the cause is not known.
- The entry tool is unavailable, has no acceptable license, or a mirror cannot be authenticated.
- A run would need a new exploit technique, a forged manifest, SEP work, or a modem probe. These are out of scope.

Diagnostic cycle rule: diagnose, apply one change from the pinned upstream or lab data, and run again. Do not make several unrelated changes between runs.

---

## M0 — Guardrails and evidence baseline

**Goal:** Make the project safe, legal, and honest before any device run.

**Prerequisites:** None.

**Work:**

1. Name an accountable owner and a lab operator.
2. Record the authorized devices, purchase or ownership proof, and restore method.
3. Quarantine the devices: no SIM, no Apple ID, no production data, no passcode data, Find My off, erase to a clean state.
4. Inspect the battery and enclosure. Record battery health if the device reports it.
5. Record the status of `usbliter8`: where it came from, mirror hash, license status, and whether M2 is allowed. If the license is unresolved, M2 stays blocked.
6. Freeze the evidence baseline in [docs/references.md](references.md). Mark every local result as absent.

**Required artifacts:**

| Host | Target |
|---|---|
| Scope and safety record in this repository | Device register using the lab template; aliases only, no serials in git |
| Entry-tool provenance note | Stock restore path and device state recorded |
| Risk list: storage, power, tool, network, data | None modified |

**Exit criteria:**

- G0 owner signs the scope and stop rules.
- Two N104 devices are reserved (one primary, one spare), or the project accepts the single-device risk in writing.
- Entry-tool status is one of: approved for M2, or blocked. A blocked status means M1 only.
- Lab thresholds are written down: maximum temperature, maximum run time, charging rule, and where the device is stored.

**Failure modes:**

| Failure | Response |
|---|---|
| Only a locked or borrowed device is available | Stop. Do not use Activation Lock bypass or account recovery. |
| No second device and no spare budget | Proceed only with written single-device risk acceptance; reduce M2/M3 test counts. |
| Entry tool has no license or no trusted source | Stop at M1. Do not look for a replacement exploit. |
| Battery is swollen or the screen is lifting | Remove from service. Do not charge or boot it. |

---

## M1 — Host tooling and research harness

**Goal:** Make inputs, checks, and logs repeatable without changing the device.

**Prerequisites:** G0 passed.

**Work:**

1. Choose one primary host (Linux x86_64 is preferred for the later AOSP build). A macOS arm64 host can be a second check host.
2. Pin every upstream commit and every tool version in `manifests/upstreams.json` and the run record. Public A13 recipes mention `ipsw` 3.1.714 and m1n1/Pico SDK toolchains; record the exact values chosen.
3. Extract candidate inputs from an operator-supplied IPSW: iBSS, DeviceTree, empty trust cache, and IM4M from the operator's saved SHSH blob for `iPhone12,1`.
4. Store the inputs under `external/blobs/`, never in git. Register each file in `manifests/blobs.json` with path, SHA-256, size, source, IPSW product/version/build, role, and license.
5. Decode the N104 device tree read-only. Record the display, touch, Wi-Fi/Bluetooth, storage, and power facts needed by later milestones.
6. Decide the early log path: DCSD serial cable, framebuffer early console, or both. Test what can be tested without the research chain.
7. Run the host readiness report and record its output.

**Required artifacts:**

| Host | Target |
|---|---|
| Pinned `manifests/upstreams.json`; local `manifests/blobs.json` with real hashes | No persistent target change |
| `out/inputs/` extraction record and hashes | N104 identifier record (alias, CPID, BDID, capacity) |
| Host tool version report and two clean extraction runs | Serial or framebuffer capture plan for M2 |
| Read-only N104 hardware fact sheet | Evidence under `logs/M1-*/` (gitignored) |

**Exit criteria:**

- G1 `scripts/verify.sh` passes on a clean checkout.
- G1 `python3 scripts/verify_pins.py --require` passes. Every upstream and GSI entry has a revision or archive hash, license, and role.
- G1 `python3 scripts/verify_blobs.py` passes for the operator's local inputs. No file under `external/blobs/` is unlisted.
- G1 Two clean extractions of the same IPSW produce the same SHA-256 for iBSS, DeviceTree, trust cache, and IM4M, or the difference is explained and recorded.
- G1 The device reports N104 with CPID `0x8030` and BDID `0x04`. If it does not, the device is not the target.
- G1 The serial/framebuffer capture choice is recorded. If no DCSD cable is available, the run plan accepts blind early failures and uses `earlycon=applefb` plus USB serial after handoff.
- G1 No writes to the phone occurred. The device still boots stock iOS.

**Failure modes:**

| Failure | Response |
|---|---|
| IM4M lacks `rdtr`, `rtsc`, or `rkrn` | Do not invent or edit one. Select another saved iPhone12,1 SHSH or stop at M1. |
| IPSW has an encrypted iBSS or the patch does not match | Switch to the other pinned public route (for example 16.4 vs 18.6.2) only after recording hashes and checking both upstreams. |
| `ipsw` version adds or drops an IMG4 compression record | Pin the known-good version. Record the version and extracted hashes. Do not use an unpinned "latest". |
| Extraction is not repeatable | Find the nondeterministic field or tool path. Do not accept "close enough" hashes. |
| No DCSD cable | Mark early logs `UNVERIFIED`; limit M2 runs to short, supervised sessions. |
| Wrong board or capacity | Stop and obtain the correct N104 target. Do not patch a different board's tree blind. |

**Timebox:** 2–4 weeks, depending on host setup and input availability. Host work can proceed if the entry tool is blocked.

---

## M2 — Minimal stage-0 handoff

**Goal:** Reach the m1n1 prompt on our N104 through the published A13 path. This project does not write a new loader.

**Prerequisites:** G1 passed; entry-tool license and M2 approval recorded.

**Work:**

1. Prepare the RP2350 board with the external `usbliter8` image. Record the image source and SHA-256. Use a short Lightning-to-USB-A cable, not a USB-C cable.
2. Preflight the phone: 30–80% charge, cool to the touch, no SIM, clean device, restore path ready.
3. Start the run from power-off. Enter DFU with the host, connect the RP2350, and capture the result. Replug the phone to the host after a successful entry.
4. Load the pinned chain from RAM: patched iBSS, N104 DeviceTree, empty trust cache, and m1n1 as the restore kernelcache, using the operator's real IM4M.
5. Capture stage markers and a full log to the m1n1 console. Do not proceed to Linux until the handoff is stable.
6. After each session, power-cycle without the board and confirm that stock iOS boots normally.

**Required artifacts:**

| Host | Target |
|---|---|
| Pinned external tool image hash; `out/loader/` payload locally | RAM-only payload; no persistent changes |
| Run IDs with attempt count, result, time to m1n1, and log | `PWND`, iBSS, and m1n1 stage markers |
| `loader/` integration notes and chain-of-trust record | Operator-visible console output and photo/log of the screen if serial is absent |

**Exit criteria:**

- G2 Entry tool use is approved and its local image SHA-256 is in the run record.
- G2 **10 cold-start sessions** are attempted. At least 8 of 10 must reach the m1n1 console. Each session starts from power-off, and a session may use up to 3 `usbliter8` entry attempts. Every attempt is logged. Two consecutive failed sessions stop the campaign.
- G2 The run log shows the `PWND` state, the iBSS stage, and the m1n1 banner for at least one complete run.
- G2 Every run uses inputs whose SHA-256 matches `manifests/blobs.json`.
- G2 No NVMe write is made. After the session, the phone boots stock iOS normally on a normal power-on.
- G2 All recurring failures are classified as entry-tool, DFU/cable, input/manifest, or handoff.

**Failure modes:**

| Observation | Likely cause | Response |
|---|---|---|
| No `PWND` marker | Wrong DFU steps, RP2040 instead of RP2350, cable/pinout, stale board firmware | Re-enter DFU; check board and cable; restart the board. Do not change the phone boot chain. |
| "Device Tree image not valid" | IM4M is not a real iPhone12,1 manifest for the needed components | Re-check SHSH extraction and tags; stop if no valid ticket exists. |
| iBoot panic right after `bootx` | Kernel payload is too large for iBoot | Move large content to the ramdisk or initramfs. Keep the kernel payload small. |
| Recovery loop after the handoff | Entry did not land, wrong iBSS patch, or the payload did not match the board | Return to the pinned path; compare hashes. After two failed diagnosis cycles, stop. |
| Blank screen and no console | No serial path, m1n1 did not reach its output stage, or framebuffer was not handed over | Use DCSD or `earlycon=applefb`; verify stage markers before changing code. |
| Device refuses to leave recovery or DFU | Entry or manifest failed; storage or boot state changed | Stop. Restore stock iOS with the operator's backup path. |

**Timebox:** 2–4 weeks. This is integration of a published path, not a research project on the BootROM. If it fails after two diagnosis cycles, write the finding and stop.

---

## M3A — Linux bring-up: serial shell

**Goal:** Boot a pinned A13 Linux kernel to a shell with no dependency on the display.

**Prerequisites:** G2 passed; kernel and m1n1 commits pinned; valid local blobs.

**Work:**

1. Pin the A13 kernel tree and m1n1 tree. Build with 16K pages and without PAC/BTI, as in the public A13 configuration.
2. Start from the upstream N104 device tree and config. Keep local changes small and listed in `kernel/README.md`.
3. Build a minimal initramfs with busybox, a shell, and logs. Use a RAM root. Do not auto-mount NVMe read-write.
4. Add USB gadget serial first. If the display is already visible, also set the public `earlycon=applefb` path.
5. Bring up the arch timer and all available CPUs. Check that no frequency-scaling driver is enabled (`cpufreq.off=1` in the public baseline).
6. Run a 30-minute soak from the serial shell while logging temperature and battery data.

**Required artifacts:**

| Host | Target |
|---|---|
| Kernel config fragment, N104 DTB build, minimal initramfs, bootargs, local build driver | RAM kernel + initrd; no disk root |
| Hashes of all outputs; two clean build hashes | Shell log, `uname`, `/proc/cpuinfo`, `/proc/device-tree` facts |
| Run records and 30-minute telemetry log | Battery, charger, and temperature readings |

**Exit criteria:**

- G3A 10 cold-start sessions reach a USB serial shell within 120 seconds of the m1n1 handoff. Up to 3 entry attempts per session are allowed; log every attempt.
- G3A The target reports a 16384-byte page size and six CPUs, and the device tree reports `apple,n104`.
- G3A The root is an initramfs. No NVMe block device is written. Any NVMe device that is present is read-only.
- G3A A 30-minute shell soak completes without a panic, watchdog reset, or USB reconnect storm. No stop threshold is crossed.
- G3A One complete serial log exists for a passing run, and no run touched persistent storage.
- G3A After a session, a normal power-on boots stock iOS.

**Failure modes:**

| Observation | Likely cause | Response |
|---|---|---|
| Kernel hangs before console | Wrong load address, cache state, DTB reservation, or missing early clock/timer setup | Compare with the pinned m1n1/kernel pair. Do not mix unrelated versions. |
| USB serial never enumerates | DWC3 gadget mode, PHY, role, or m1n1 handoff state | Check the upstream gadget configuration; use DCSD/framebuffer logs to see how far boot got. |
| GNU/Linux boots but a process crashes on alignment | 4K assumption in a 16K kernel | Use only 16K-compatible binaries for bring-up. |
| `cpufreq ... Failed ... -5` spam | DVFS path is not stable on A13 | Disable frequency scaling. Log the fixed clock. |
| Reboot or watchdog during soak | Power, thermal, timer, or driver fault | Stop. Inspect logs. Add telemetry; do not hide it with a watchdog disable. |
| NVMe appears writable | Write gate is missing | Do not mount it. Fix the gate before any write test. |

**Timebox:** 4–8 weeks. The upstream path reduces this to integration, but A13 kernel details are still research-grade.

---

## M3B — Framebuffer, touch, and network

**Goal:** Turn the serial Linux shell into a usable local console for the Android layer.

**Prerequisites:** G3A passed.

**Work:**

1. Enable `simpledrm` and a framebuffer console on the framebuffer left by iBoot. Check resolution, stride, and color order.
2. Enable touch through the pinned A13 SPI/HID path. Load the panel's firmware from the operator's own image. Calibrate the panel on this phone.
3. Enable USB CDC-ECM networking, DHCP, and SSH. Use an isolated network or direct host link.
4. Optional, after the gate is safe: bring up Wi-Fi/Bluetooth through the pinned PCIe/SMC path. Keep L1 ASPM off if the pinned upstream requires it. Extract per-device calibration from the operator's phone.
5. Record power, temperature, and charging data during a 20-minute active run. Test screen blank/unblank if the pinned backlight path supports it.

**Required artifacts:**

| Host | Target |
|---|---|
| Updated config/DT overlay, initramfs with network and input tools, run scripts | RAM payload with framebuffer console, touch, USB network |
| Framebuffer test pattern and expected pixel checksum | Touch event log and calibration values |
| Network/SSH log, telemetry, and photos of the panel (no serial numbers) | Host DHCP lease and SSH session transcript |

**Exit criteria:**

- G3B 5 cold-start sessions reach a readable framebuffer console on the panel.
- G3B The framebuffer test pattern fills the panel with correct orientation and no row skew. Corner markers appear at all four corners.
- G3B 100 touches across 5 screen regions produce 100 input events at the expected locations after calibration (within 20 pixels).
- G3B The host gets a DHCP address, and SSH or serial works on 5 of 5 sessions.
- G3B A 20-minute active run with console updates and touches completes with no reset and no stop threshold crossed.
- G3B No NVMe writes occur. The phone still boots stock iOS after power cycle.
- G3B Wi-Fi and Bluetooth, if enabled, scan and connect on our unit. If not enabled, record them as `UNVERIFIED`; they are not a G3B requirement.

**Failure modes:**

| Observation | Likely cause | Response |
|---|---|---|
| No `/dev/fb0` or no simpledrm card | Bootstrap framebuffer missing, DT node mismatch, or driver not enabled | Check the public m1n1/iBoot framebuffer handoff. Do not write a native display driver in this stage. |
| Console visible but rows skew | Stride or width mismatch | Use the four-corner test pattern and correct the framebuffer geometry. |
| Panel dark but touch works | Backlight not enabled or DWI path differs | Check the pinned DWI backlight path; record as a blocker for M4 if unreadable. |
| Touch does not probe | SPI node, reset/interrupt line, or firmware personality mismatch | Check the public A13 touch docs and per-unit panel personality. Do not use another panel's firmware blindly. |
| USB network drops after suspend | Known DWC3/s2idle issue in public A13 work | Do not use suspend in M3B. Keep the cable connected and log it. |
| Wi-Fi stops after seconds | L1 ASPM or power rail issue | Follow the pinned power and ASPM settings. If it still fails, leave Wi-Fi out of M4. |

**Timebox:** 3–6 weeks.

---

## M4A — Software presenter smoke test on Linux

**Goal:** Prove the CPU-to-panel path outside Android before adding the Android graphics stack.

**Prerequisites:** G3B passed.

**Work:**

1. Probe the `simpledrm` DRM device: dumb buffer creation, mmap, framebuffer formats, page flip or atomic commit, and fbdev fallback.
2. Write a small CPU presenter test that draws a pattern and copies it to the screen. Record the stride and format.
3. Run 100 fills and copies and measure the median frame time. This is a baseline, not a target.
4. Exercise blank/unblank 20 times.
5. Choose the first Android graphics path based on evidence: DRM composer plus CPU allocator if `simpledrm` supports it, or a small fail-safe fbdev presenter otherwise. Record the choice.

**Required artifacts:**

| Host | Target |
|---|---|
| Presenter source, build script, and test pattern hashes | RAM Linux with test presenter |
| Frame-time and blank/unblank logs | Visible panel output, photos without serial numbers |
| Architecture decision note for M4B | No persistent storage |

**Exit criteria:**

- G4A A test pattern covers the panel with correct geometry and color order.
- G4A 100 frame fills/copies complete with no kernel display error. The median and worst frame time are recorded.
- G4A 20 blank/unblank cycles complete with no panic or reset.
- G4A The graphics path decision is written down with the evidence that supports it.

**Failure modes:**

| Observation | Response |
|---|---|
| `simpledrm` lacks the needed DRM ioctls | Use the fbdev fallback. Record the limit for the composer. |
| Screen output is offset or skewed | Fix geometry and format before Android. |
| No display after blanking | Do not use blanking in M4B. Restore at boot. |
| Presenter starves the system | Lower the test rate; record the cost. Use a single small presenter, not a busy loop. |

**Timebox:** 2–4 weeks.

---

## M4B — AOSP/GSI with software rendering

**Goal:** Boot a pinned Android 16-generation GSI to a launcher on the panel with CPU rendering and fail-closed stubs.

**Prerequisites:** G4A passed; GSI, kernel, and graphics components pinned; M4A decision made.

**Work:**

1. Pin the AOSP/GSI source and build target. Use a 64-bit, page-size-agnostic Android 16 baseline that supports 16K kernels. Rebuild all added native binaries with 16K ELF alignment.
2. Add the minimum kernel features Android needs for bring-up: binder (legacy device nodes if first-stage init requires them), memfd, dma-buf, and the required graphics memory path. Keep changes in a patch series.
3. Build the device glue: init scripts, ueventd, `fstab` with tmpfs `/data`, touch mapping, and a CPU buffer allocator.
4. Install the M4A presenter or the chosen DRM composer/allocator pair. Use SwANGLE: ANGLE for GLES over SwiftShader's Vulkan implementation. Use the CPU path for SurfaceFlinger composition. No GPU HAL.
5. Install fail-closed HAL stubs for internal audio, camera, cellular, GNSS, NFC, biometrics, vibrator, sensors, and native GPU acceleration. Stubs must return `UNSUPPORTED`, not fake success.
6. Bring up `adbd` over USB. Use USB networking for logs if `adbd` is late. Do not require Android Wi-Fi UI for the gate.
7. Keep `/data` in RAM. Do not put Android data on raw NVMe. Do not erase iOS for this milestone.
8. Run a 30-minute UI soak and collect `dumpsys`, frame-time, memory, temperature, and power data.

**Required artifacts:**

| Host | Target |
|---|---|
| Pinned GSI build or verified GSI artifact; vendor image; update payload; initramfs | RAM Android boot with tmpfs `/data` |
| `hal-stubs/` service set and audit list; SELinux policy notes | Launcher, Settings, touch, `adbd` |
| Build hashes for two clean builds; SBOM and license list | Logs, screenshots of launcher and Settings, frame-time and telemetry data |

**Exit criteria:**

- G4B The 16K kernel boots with a 16K-aligned Android userspace. All executable ELF files used by the boot path and all added vendor libraries have `PT_LOAD` alignment of at least 16 KiB. No 32-bit binary is needed for boot.
- G4B **3 of 3 cold-start sessions** reach the launcher within 5 minutes of the m1n1 handoff. A crash loop does not count as a pass.
- G4B The launcher is visible on the panel through CPU composition. Settings opens from touch. 20 touches in 5 screen regions produce 20 events at the expected locations (within 20 pixels).
- G4B `adb shell` works. `dumpsys SurfaceFlinger` and graphics logs show client/CPU composition and SwANGLE. No native GPU HAL is loaded.
- G4B The stub audit shows every listed missing block returns `UNSUPPORTED`. No audio, camera, modem, GNSS, NFC, biometric, or GPU service reports success.
- G4B A 30-minute soak with the launcher and Settings completes without a panic or reboot, and no lab stop threshold is crossed. The median UI frame time and memory use are recorded.
- G4B `/data` is tmpfs, no NVMe write occurs, and a normal power-on still boots stock iOS.
- G4B Two clean builds of the project layer reproduce the same artifact hashes. AOSP/GSI differences are listed and explained. `hash_tree.py` comparison is recorded.

**Failure modes:**

| Observation | Likely cause | Response |
|---|---|---|
| `zygote64` or ART aborts on alignment | 4K-only library or misaligned ELF segment | Rebuild the library with 16K alignment. Do not patch ART to ignore the check. |
| SurfaceFlinger starts, no image | Composer/allocator not bound, SELinux denial, or fbdev permission | Check logs, device nodes, and service startup. Fall back to the M4A presenter if needed. |
| Boot loops after enabling SwiftShader | Memory pressure, missing shader cache path, or wrong SwANGLE files | Use the smaller test target, disable shader pre-run caches, and inspect `logcat`. |
| Touch axes are rotated or offset | Input mapping or calibration | Fix the mapping in the device glue, not in the kernel if the raw events are correct. |
| `adbd` does not appear | USB gadget/functionfs, init order, or SELinux | Use serial logs and USB network. Fix the gadget configuration; do not weaken SELinux globally as a final fix. |
| Thermal shutdown or large slowdown | CPU rendering cost and weak power profile | Lower the test scope; record the limit. Do not call the result a ROM. |
| Any I/O error against NVMe | Storage path or write gate failure | Stop immediately. Restore stock iOS and inspect before retrying. |

**Exit result:** This is a research image with CPU rendering. It is not a daily driver. Native display, GPU, internal audio, camera, cellular, stable power management, and user-data persistence are later projects, if they are ever started.

**Timebox:** 8–16 weeks. The graphics stack and 16K GSI integration are the highest-risk parts.

---

## Gate evidence format

Every gate needs a short record under `logs/<gate>-<date>-<run-id>/` (gitignored) and a summary in the pull request or report:

```text
Gate: G2
Date/time:
Operator:
Device alias: N104-01
Host: OS, kernel, commit
Inputs: manifest hash, iBSS hash, DT hash, IM4M hash, tool image hash
Entry attempts:
Stage reached:
Result: pass / fail
Evidence: log paths, photos, screen checksum
Temperature and charge before/after:
Changes from previous run:
Next action:
```

Do not include ECID, serial numbers, MAC addresses, Wi-Fi keys, or Apple account data in a shared record.
