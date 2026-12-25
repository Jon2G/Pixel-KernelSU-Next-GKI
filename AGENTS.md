# Agent instructions — Pixel-KernelSU-Next-GKI

This repo documents how to rebuild KernelSU-Next + SUSFS GKI kernels for the
**Pixel 11 Pro XL (`kodiak`)**. Prefer these docs and `patches/` over
re-discovering fixes from local workarea notes.

## Hard agreements (do not violate)

### Device

- Target is **Pixel 11 Pro XL (`kodiak`) only**.
- Never flash `kodiak` images on `cubs` (Pixel 11), `grizzly` (Pixel 11 Pro),
  or `yogi` (Pixel 11 Pro Fold). Shared factory `require board=` lines are a
  bootloader family, not permission to cross-flash.
- Never flash Pixel 10 (`mustang`) images or the Pixel 10 userspace
  `susfs4ksu` module zip (`v2.3.0`) on `kodiak`.

### Flashing

- Flash **`boot` on the current/active slot only**.
- Never flash the inactive slot, never `fastboot set_active`, never flash
  `vbmeta`, never `--disable-verity` / `--disable-verification`.
- Never flash bootloader, radio, `init_boot`, `vendor_boot`, or
  `vendor_kernel_boot` for a kernel update.
- Never run `flash-all.sh` or `fastboot -w update`.
- Always RAM-boot first (`fastboot boot`), confirm stock `uname -a` and
  `CONFIG_KSU=y` (via manager or `extract-ikconfig` / `/proc/config.gz`),
  then write `boot`.
- Keep the stock `uname` identity (banner pins). Do not spoof
  `/proc/config.gz`.

### Build

- Build with **`--lto=none` only**. Do not use `--lto=thin`.
- Do not edit `common/init/Kconfig` or `common/modules.bzl` to work around
  thin LTO (both were tried and reverted).
- Keep Bazel `out/` on **ext4**.
- Do not install the release LKM `aarch64_android16-6.12_kernelsu.ko`.
- Do not use release / pershoot / `dev-susfs` trees that change UAPI without a
  matching manager APK.
- Wi-Fi fix: remove `protected_module_names_list` from the `kernel_aarch64`
  target in `common/BUILD.bazel` only. Leave other targets alone.

### Modules / backup

- **Do not** implement or maintain root-module backup, library export, or
  module reinstall tooling in this repo. That belongs to
  [RootModuleVault](https://github.com/Jon2G/RootModuleVault) (desktop ADB
  module library + restore). Keep this repo focused on GKI kernel build,
  patch, flash, and verify.
- Still document kernel-relevant module gotchas (e.g. do not install Pixel 10
  `susfs4ksu` v2.3.0 on `kodiak`) in `docs/troubleshooting.md`.

### Repo hygiene

- Do not commit binaries (`*.img`, `Image`, `*.ko`), device dumps, serials, or
  the spoofed manager APK.
- Do not change git config.
- Do not commit the home/`~/dev` repo or full `gki-kodiak` trees into this repo.

## Canonical docs

| Doc | Purpose |
| --- | --- |
| [docs/build-guide.md](docs/build-guide.md) | Host tools, `repo` sync, Kleaf build, magiskboot repack |
| [docs/patches-and-config.md](docs/patches-and-config.md) | Config fragment, apply order for `patches/` |
| [docs/flashing-and-recovery.md](docs/flashing-and-recovery.md) | OTA order, flash rules, rollback |
| [docs/troubleshooting.md](docs/troubleshooting.md) | Build/runtime failures, Wi-Fi, modules/LSPosed |
| [docs/history.md](docs/history.md) | Known-good checksums for `CP4A.261205.008.B2` and prior builds |
| [patches/README.md](patches/README.md) | Patch apply order and base commits |

## Current verified pins (`CP4A.261205.008.B2`)

- GKI manifest: `common-android16-6.12-sp`
- `kernel/common`: `da51e9e59a3c22ef95609bd38cbf50064ae62f45`
- Stock uname: `6.12.81-android16-6-gda51e9e59a3c-ab16583845-4k`
- Stock banner timestamp: `Tue Oct 13 03:15:38 UTC 2026` (`kleaf@build-host`, Clang `r536225` / `14043575`)
- Bootloader: `spacecraft-17.4-16778810`
- KernelSU-Next: `v3.4.2` (`4c706b5938665866ebe16944a481a7b91e3396af`), version `33355`, UAPI `5`
- SUSFS: `gki-android16-6.12-dev` @ `c17228c8`, `v2.4.0`

Build command:

```bash
tools/bazel run --config=fast --lto=none --config=stamp //common:kernel_aarch64_dist
```
