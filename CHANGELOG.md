# Changelog

All notable kernel builds are documented here, newest first.
Binaries are attached to the matching GitHub Release (`v<kernel>-ksu<version>-susfs<version>`).

For full checksums, local artifact paths, and earlier Pixel 10 (`mustang`)
reference builds, see [docs/history.md](docs/history.md).

## Unreleased

## v6.12.81-ksu3.4.2-susfs2.4.0-cp4a.261205.008.b2 — 2026-12-25

- Target: Pixel 11 Pro XL (`kodiak`), `CP4A.261205.008.B2` (`16937301`, SPL `2026-12-05`)
- Bootloader: `spacecraft-17.4-16778810` (up from `spacecraft-17.4-16729013`)
- Kernel: `6.12.81-android16-6-gda51e9e59a3c-ab16583845-4k` (`--lto=none`, `clang-r536225`, `Tue Oct 13 03:15:38 UTC 2026`)
- `kernel/common`: `da51e9e59a3c22ef95609bd38cbf50064ae62f45` (6 upstream files changed vs November `f5369e7496cb`; patches `0001` and `0002` applied cleanly with zero rejects)
- KernelSU-Next: `v3.4.2` (`4c706b59`, version `33355`, UAPI `5`, built-in GKI2 — latest official release)
- SUSFS: `v2.4.0` (`gki-android16-6.12-dev` @ `c17228c8`, paired with `susfs4ksu v2.4.0-R28` module)
- Built `Image` sha256: `017585e44fbb6693814e91769e2602ccfeba66a9297caad12e8431eb1effe006`
- Repacked `boot.img` sha256: `10cd4bf9ab92b9e24618008dbd994f2288ec44f33533676671a02931d5c8c49b` (`new-boot-cp4a.261205.008.b2.img`, active slot `_a`, zero data wipe)
- Stock `boot.img` sha256: `9e1908aa1b75233994ddc94359dae36aac70d1de0e4ae9c2c0413e154647ce3b` (`boot-stock-cp4a.261205.008.b2.img`)
- Verified: `CONFIG_KSU=y`, `CONFIG_KSU_SUSFS=y`, `CONFIG_LTO_NONE=y`, `CONFIG_RUST=y`, `CONFIG_MODULE_SIG_PROTECT_LIST=""`, Wi-Fi connected, **TELCEL LTE voice + data IN_SERVICE** (carrier aggregation verified on SIM slot 1), 19 KernelSU modules + 12 Vector/LSPosed modules preserved across non-wiping full OTA sideload.
- Upstream note: `susfs4ksu` `gki-android16-6.12-dev` tip `64f93f0` includes a large `10_enable_susfs_for_ksu.patch` sync with Dec 2026 `tiann/KernelSU` (ahead of KernelSU-Next `v3.4.2`); held at `c17228c8` for stability until the next KernelSU-Next release.

- Prior repo migration:
  - Migrated local Pixel 11 Pro XL (`kodiak`) build notes, config fragment
    (`configs/ksu.fragment`), flashing/recovery guide, troubleshooting log, build
    history, and `scripts/verify-device.sh` into the repository.
  - Added `AGENTS.md` / `.cursor/rules/ksu-gki-safety.mdc`, filled reproducible
    build TODOs (repo init, magiskboot repack, `extract-ikconfig`), and exported
    reviewed `patches/` for common + KernelSU-Next.
  - Dropped `scripts/migrate-ksu.sh` / `migrate-config`; root module backup and
    restore belong to [RootModuleVault](https://github.com/Jon2G/RootModuleVault).

## v6.12.81-ksu3.4.2-susfs2.4.0 — 2026-11-14

- Target: Pixel 11 Pro XL (`kodiak`), `CP4A.261105.040.D1` (`16731845`, SPL `2026-11-05`)
- Kernel: `6.12.81-android16-6-gf5369e7496cb-ab16467452-4k` (`--lto=none`, `clang-r536225`)
- KernelSU-Next: `v3.4.2` (`4c706b59`, version `33355`, UAPI `5`, built-in GKI2)
- SUSFS: `v2.4.0` (`gki-android16-6.12-dev` @ `c17228c8`)
- Repacked `boot.img` sha256: `9ee0443911169c60ad8d0ef7955034e236649bd077bba872e79cc585f887d876`
- Changes: removed `protected_module_names_list` from `kernel_aarch64` so unsigned vendor Wi-Fi modules load (`CONFIG_MODULE_SIG_PROTECT_LIST=""`).
- Known issues: mobile data not yet tested (no SIM present during verification); no userspace SUSFS `v2.4.0` module installed yet.
- Supersedes the initial 2026-11-13 `kodiak` build (same path, overwritten), which left `protected_module_names_list` enabled and broke Wi-Fi.

## Release history notes

- Release tag scheme: `v<kernel>-ksu<version>-susfs<version>` (with optional `-<build>` suffix when kernel/KSU/SUSFS versions match a prior release, e.g. `v6.12.81-ksu3.4.2-susfs2.4.0-cp4a.261205.008.b2`).
- `v6.12.81-ksu3.4.2-susfs2.4.0` (November `CP4A.261105.040.D1`) and `v6.12.81-ksu3.4.2-susfs2.4.0-cp4a.261205.008.b2` (December `CP4A.261205.008.B2`) are published as GitHub Releases with `Image`, `new-boot-*.img`, and `SHA256SUMS`.
