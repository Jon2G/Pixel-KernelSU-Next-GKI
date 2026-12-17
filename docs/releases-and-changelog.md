# Releases and changelog

Previous and future kernel builds are archived as GitHub Release assets,
never committed to git.

## Versioning

- Release tags use the scheme `v<kernel>-ksu<version>-susfs<version>`
  (for example `v6.6.57-ksu1.0.1-susfs1.5.5`), so the kernel, KernelSU Next, and SUSFS
  versions are readable directly from the tag.
- One release per build, with the flashable artifact(s) attached.

## Each release includes

- Kernel artifact(s) as release assets
- Kernel version, Android build / patch level it targets
- KernelSU Next and SUSFS versions included
- Changes since the previous build
- Known issues

## Changelog

See [CHANGELOG.md](../CHANGELOG.md). Every release gets an entry there too,
so the history is readable without opening each release page.

## Backfill

- TODO(owner): upload previous kernel builds as releases, oldest first,
  with whatever notes survive for each one.
