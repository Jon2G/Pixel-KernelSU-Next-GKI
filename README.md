# Pixel-KernelSU-Next-GKI

Documentation, helper scripts, and release archive for manually compiled GKI
kernels for the **Pixel 11 Pro XL (`kodiak`)**, built with **KernelSU-Next**
(built-in GKI mode) and **SUSFS** support.

Kernel binaries are **not** committed to git. They live as assets on
[GitHub Releases](https://github.com/Jon2G/Pixel-KernelSU-Next-GKI/releases),
one release per build, tagged `v<kernel>-ksu<version>-susfs<version>`
(for example `v6.12.81-ksu3.4.2-susfs2.4.0`).

## Current target

| Item | Value |
| --- | --- |
| Device | Pixel 11 Pro XL (`kodiak`) |
| Android build | `CP4A.261105.040.D1` (`16731845`, SPL `2026-11-05`) |
| Kernel | `6.12.81-android16-6-gf5369e7496cb-ab16467452-4k` |
| KernelSU-Next | `v3.4.2` (`4c706b59`, version `33355`, UAPI 5, built-in GKI2) |
| SUSFS | `v2.4.0` (`gki-android16-6.12-dev` @ `c17228c8`) |
| Partition flashed | `boot` (active slot only) |

Do not flash `kodiak` images on `cubs` (Pixel 11), `grizzly` (Pixel 11 Pro), or
`yogi` (Pixel 11 Pro Fold) even when factory zips share a `require board=` line.

## Quick start

Update order: install the monthly Android OTA first (sideloaded while on stock
or a compatible kernel), then compile, test with `fastboot boot`, and flash the
kernel for that patch level.

1. Prepare the host and sync `common-android16-6.12-sp` pinned to the stock
   kernel commit. See [docs/build-guide.md](docs/build-guide.md).
2. Integrate KernelSU-Next, SUSFS, `configs/ksu.fragment`, the stock banner
   pins, and the `protected_module_names_list` fix via
   [patches/](patches/) (apply order in [patches/README.md](patches/README.md)).
   Details: [docs/patches-and-config.md](docs/patches-and-config.md).
3. Build with Kleaf using `--lto=none` (required to keep Rust/binder/ashmem
   enabled):

   ```bash
   tools/bazel run --config=fast --lto=none --config=stamp //common:kernel_aarch64_dist
   ```

4. Repack the stock `boot.img` (`HEADER_VER 4`, `lz4_legacy`, ramdisk size 0)
   with the built `Image`, verify the banner and config, test via
   `fastboot boot`, and flash `boot` on the active slot only. See
   [docs/flashing-and-recovery.md](docs/flashing-and-recovery.md).
5. Verify root and SUSFS after boot using `scripts/verify-device.sh`.

## Agent / rebuild entry points

- [AGENTS.md](AGENTS.md) — hard flash/build agreements for future agents
- [patches/](patches/) — reviewed apply-order diffs for `common/` and KernelSU-Next (`patches/README.md`)

## Documentation

- [Build guide](docs/build-guide.md) — host environment, toolchain, sources, build and packaging steps
- [Patches and configuration](docs/patches-and-config.md) — KernelSU-Next, SUSFS, `ksu.fragment`, and local diffs
- [Flashing and recovery](docs/flashing-and-recovery.md) — OTA order, `fastboot` rules, verification, rollback
- [Build history](docs/history.md) — previous builds, checksums, and current flashed image
- [Troubleshooting](docs/troubleshooting.md) — build/runtime issues, Wi-Fi fix, module/LSPosed notes, recovery
- [Releases and changelog](docs/releases-and-changelog.md) — tag scheme and release archival checklist
- [CHANGELOG.md](CHANGELOG.md) — chronological release log

## Helper scripts

- `scripts/verify-device.sh` — read-only post-boot verification via `adb`
- `scripts/migrate-ksu.sh` — migrate KernelSU-Next modules, profiles, settings, and LSPosed state from an older rooted device (dry-run by default; requires `--apply`)
- `scripts/migrate-config/` — template configuration files used by `migrate-ksu.sh`

## What you must supply locally

- Unlocked bootloader on the target Pixel 11 Pro XL (`kodiak`)
- Official Google factory zip and full OTA zip matching the installed patch level
- Spoofed KernelSU-Next manager APK matching the built kernel version/UAPI
- `magiskboot` (or equivalent boot image unpack/repack tool)
- Device serial numbers exported via environment variables when using `scripts/`

## Disclaimer

Custom kernels can brick a device or break verified boot and OTA updates.
Flash at your own risk, keep a matching stock `boot.img` handy, and read
[docs/flashing-and-recovery.md](docs/flashing-and-recovery.md) before flashing.
