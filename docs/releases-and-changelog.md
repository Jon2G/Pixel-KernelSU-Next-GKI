# Releases and changelog

Previous and future kernel builds are archived as GitHub Release assets,
never committed to git.

## Versioning

- Release tags use the scheme `v<kernel>-ksu<version>-susfs<version>`
  (for example `v6.12.81-ksu3.4.2-susfs2.4.0`), so the kernel, KernelSU-Next,
  and SUSFS versions are readable directly from the tag.
- One release per build, with the flashable artifact(s) attached.

## Each release includes

- Kernel artifact(s) as release assets (e.g., `new-boot-<build>.img` and SHA-256 checksum)
- Kernel version, Android build / patch level it targets
- KernelSU-Next and SUSFS versions included
- Changes since the previous build
- Known issues

## Changelog and build history

See [CHANGELOG.md](../CHANGELOG.md) for release entries and
[docs/history.md](history.md) for the full build history table, checksums, and
earlier reference builds.

## Backfill & pending releases

- **December 2026 (`CP4A.261205.008.B2`):** `v6.12.81-ksu3.4.2-susfs2.4.0-cp4a.261205.008.b2`
  (`new-boot-cp4a.261205.008.b2.img`, sha256 `10cd4bf9ab92b9e24618008dbd994f2288ec44f33533676671a02931d5c8c49b`,
  `Image` sha256 `017585e44fbb6693814e91769e2602ccfeba66a9297caad12e8431eb1effe006`,
  stock `boot.img` sha256 `9e1908aa1b75233994ddc94359dae36aac70d1de0e4ae9c2c0413e154647ce3b`).
  Note: suffix `-cp4a.261205.008.b2` disambiguates this release from the November build sharing the same kernel/KSU/SUSFS version numbers.
- Published November release: `v6.12.81-ksu3.4.2-susfs2.4.0` (`new-boot-cp4a.261105.040.d1.img`,
  sha256 `9ee0443911169c60ad8d0ef7955034e236649bd077bba872e79cc585f887d876`).
- Note: the initial 2026-11-13 `kodiak` build (before the Wi-Fi fix) was
  overwritten locally at the same filename and is no longer available as a
  binary; it is documented in [docs/history.md](history.md).
