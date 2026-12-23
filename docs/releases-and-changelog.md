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

## Backfill

- TODO: upload `v6.12.81-ksu3.4.2-susfs2.4.0` (`new-boot-cp4a.261105.040.d1.img`,
  sha256 `9ee0443911169c60ad8d0ef7955034e236649bd077bba872e79cc585f887d876`) as a
  GitHub Release asset.
- Note: the initial 2026-11-13 `kodiak` build (before the Wi-Fi fix) was
  overwritten locally at the same filename and is no longer available as a
  binary; it is documented in [docs/history.md](history.md).
