# Pixel-KernelSU-Next-GKI

Documentation and release archive for my manually compiled GKI kernels for the
Pixel 11 Pro XL, built with KernelSU Next and SUSFS support.

This repository is the single place for:

- The exact build process I use, step by step
- Patches and kernel configuration notes
- Flashing and recovery procedures
- Previous kernel builds, published as GitHub Release assets with a changelog

Kernel binaries are **not** committed to git. They live as assets on
[GitHub Releases](https://github.com/Jon2G/Pixel-KernelSU-Next-GKI/releases),
one release per build, tagged `v<kernel>-ksu<version>-susfs<version>`
(for example `v6.6.57-ksu1.0.1-susfs1.5.5`).

## Documentation

- [Build guide](docs/build-guide.md) — toolchain, sources, and the full manual build
- [Patches and configuration](docs/patches-and-config.md) — KernelSU Next, SUSFS, defconfig changes
- [Flashing and recovery](docs/flashing-and-recovery.md) — install, verify, and roll back safely
- [Releases and changelog](docs/releases-and-changelog.md) — versioning and how previous kernels are archived

## Status

Work in progress. Sections marked `TODO(owner)` are placeholders for the exact
commands and versions from my current setup, to be filled in as I document the
process and upload previous builds.

## Disclaimer

Custom kernels can brick a device or break verified boot and OTA updates.
Flash at your own risk, keep a stock boot image handy, and read the recovery
notes before installing anything.
