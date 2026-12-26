# hal-stubs/ — fail-closed Android hardware policy

This directory defines what Android may use on the A13 research image. The rule is simple: a missing block must report `UNSUPPORTED`. It must not pretend to work.

## Software-rendered path (real components, not stubs)

These are required to work for M4:

| Function | Planned implementation | Gate |
|---|---|---|
| Display presentation | M4A CPU presenter on `simpledrm`/fbdev, or a DRM composer/allocator pair if M4A proves it | G4A, G4B |
| Buffer allocation | CPU-visible buffers; no GPU allocation | G4B |
| GLES rendering | ANGLE over SwiftShader Vulkan (SwANGLE) | G4B |
| Surface composition | SurfaceFlinger client/CPU composition | G4B |
| Touch input | Linux evdev events mapped to Android input | G3B, G4B |
| USB debug | DWC3 gadget with functionfs for `adbd` (or USB network fallback for logs) | G4B |
| Data | tmpfs `/data`; no raw NVMe data | G4B |

## Stub policy

A stub is required for every block without a safe driver. Stubs must:

- return `UNSUPPORTED`, `NOT_SUPPORTED`, or the equivalent error for the interface version;
- produce a clear log line once, not a crash loop;
- never return fake success, fake input, or fake telemetry;
- never touch the SEP, modem, camera, or Apple firmware.

## Planned stubs

The machine-readable list is in [manifest.json](manifest.json). Summary:

| Block | Behavior |
|---|---|
| Internal audio (speaker, microphone, voice path) | Unsupported; no fake audio |
| Camera | Unsupported; no camera service |
| Cellular radio / modem | Unsupported; no SIM, call, SMS, or data path |
| GNSS | Unsupported |
| NFC | Unsupported |
| Biometrics / Face ID | Unsupported; SEP not accessible |
| Vibrator / haptics | Unsupported |
| Sensors (accelerometer, gyroscope, light) | Unsupported in M4; optional later research |
| Native GPU acceleration | Unsupported; apps use SwANGLE only |

Bluetooth audio is not a stub. It is an optional real path through the Broadcom module after M3B/M4 work. It is not required for the gate.

## Status

No stub source exists yet. The manifest is a policy list, not an installed package. The list of installed services must match the manifest at gate G4B.
