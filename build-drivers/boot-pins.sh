#!/usr/bin/env bash
# Shared Orchard boot pins for build-drivers/loader.sh (M2) and
# build-drivers/kernel.sh (M3A, --boot). Source this file; it defines
# variables only. Do not execute it.
#
# Pins must match manifests/upstreams.json and docs/07-decisions.md (D-005,
# D-006). scripts/verify_boot_pins.py checks the values against the manifest
# and fails if either driver defines a shared pin itself.

# Orchard CLI: OrchardLinux/tools release v0.4.57.
ORCHARD_TOOLS_VERSION="v0.4.57"
ORCHARD_TOOLS_COMMIT="64eead0d120bf3f1c2779ed0c4df582ea017a6e7"
ORCHARD_TOOLS_VERSION_TEXT="orchard 0.4.57 (64eead0d120b)"

# SHA-256 of the orchard CLI release assets for v0.4.57.
SHA_LINUX_X86_64="2140d570253d3780d9f187b54b9996364d890a10f3afb04044e208fad6e3acfc"
SHA_LINUX_AARCH64="0c16e26960cc3a0e90ffba0268bed60470623d14817ded37515b7e025f90f2e0"
SHA_MACOS="e32e298d4a4f0f05fa72db3c9d92004180d5a0725b84b92923fc14a15f72cce9"

# Orchard data commit and the matching Orchard build release.
ORCHARD_DATA_URL="https://github.com/OrchardLinux/orchard.git"
ORCHARD_DATA_COMMIT="b4ed40327ba58154fc692c851d601994080092a2"
ORCHARD_BUILD_TAG="dev-20261225.2229"

# Pinned m1n1 Mach-O for the ibss route, from the Orchard build that matches
# the pinned data commit (dev-20261225.2229: orchard b4ed403, m1n1 5d9b9a0).
M1N1_SOURCE_COMMIT="5d9b9a0beba934aa37e76167bb2a05b9a1d5a95e"
M1N1_ASSET="m1n1-idevice.macho"
M1N1_URL="https://github.com/OrchardLinux/orchard/releases/download/$ORCHARD_BUILD_TAG/$M1N1_ASSET"
M1N1_SHA256="211c6ac268ecc7ec9661a49c7fa20345fdb7e5557269076c77a8281896eaa7a4"
M1N1_BYTES=1114112
