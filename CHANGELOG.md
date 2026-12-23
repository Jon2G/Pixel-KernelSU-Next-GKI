# Changelog

All notable kernel builds are documented here, newest first.
Binaries are attached to the matching GitHub Release (`v<kernel>-ksu<version>-susfs<version>`).

For full checksums, local artifact paths, and earlier Pixel 10 (`mustang`)
reference builds, see [docs/history.md](docs/history.md).

## Unreleased

- Migrated local Pixel 11 Pro XL (`kodiak`) build notes, config fragment
  (`configs/ksu.fragment`), flashing/recovery guide, troubleshooting log, build
  history, and `scripts/verify-device.sh` into the repository.
- Added `AGENTS.md` / `.cursor/rules/ksu-gki-safety.mdc`, filled reproducible
  build TODOs (repo init, magiskboot repack, `extract-ikconfig`), and exported
  reviewed `patches/` for common + KernelSU-Next.
- Dropped `scripts/migrate-ksu.sh` / `migrate-config`; root module backup and
  restore belong to [RootModuleVault](https://github.com/Jon2G/RootModuleVault).

## v6.12.81-ksu3.4.2-susfs2.4.0 — 2026-11-14 (pending release upload)

- Target: Pixel 11 Pro XL (`kodiak`), `CP4A.261105.040.D1` (`16731845`, SPL `2026-11-05`)
- Kernel: `6.12.81-android16-6-gf5369e7496cb-ab16467452-4k` (`--lto=none`, `clang-r536225`)
- KernelSU-Next: `v3.4.2` (`4c706b59`, version `33355`, UAPI `5`, built-in GKI2)
- SUSFS: `v2.4.0` (`gki-android16-6.12-dev` @ `c17228c8`)
- Repacked `boot.img` sha256: `9ee0443911169c60ad8d0ef7955034e236649bd077bba872e79cc585f887d876`
- Changes: removed `protected_module_names_list` from `kernel_aarch64` so unsigned vendor Wi-Fi modules load (`CONFIG_MODULE_SIG_PROTECT_LIST=""`).
- Known issues: mobile data not yet tested (no SIM present during verification); no userspace SUSFS `v2.4.0` module installed yet.
- Supersedes the initial 2026-11-13 `kodiak` build (same path, overwritten), which left `protected_module_names_list` enabled and broke Wi-Fi.

## Release history notes

- Release tag scheme: `v<kernel>-ksu<version>-susfs<version>` (for example `v6.12.81-ksu3.4.2-susfs2.4.0`).
- TODO: upload `v6.12.81-ksu3.4.2-susfs2.4.0` release asset (`new-boot-cp4a.261105.040.d1.img`).
