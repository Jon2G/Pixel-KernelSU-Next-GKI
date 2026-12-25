# Patches

Reviewed working-tree diffs exported from the verified `CP4A.261205.008.B2`
build (originally created for `CP4A.261105.040.D1`; `0001`, `0002`, and `0004`
applied cleanly onto `da51e9e59a3c` with zero rejects, and `0003` was re-pinned
to the December stock banner). Apply against the pinned bases below. Do not
commit these changes back into the upstream GKI / KernelSU-Next trees unless
you intentionally fork them.

## Base commits

| Tree | Path in `$TREE` | Base |
| --- | --- | --- |
| `kernel/common` | `common/` | `da51e9e59a3c22ef95609bd38cbf50064ae62f45` (`CP4A.261205.008.B2`, Dec 2026) |
| `kernel/build` (Kleaf) | `build/kernel/` | whatever `repo sync` fetched for `common-android16-6.12-sp` (banner pin is a one-line host export) |
| KernelSU-Next | `KernelSU-Next/` | tag `v3.4.2` (`4c706b5938665866ebe16944a481a7b91e3396af`) |
| SUSFS sources | copied into `common/` | `susfs4ksu` `gki-android16-6.12-dev` @ `c17228c8` |

`$TREE` is the GKI repo checkout (e.g. `gki-kodiak`).

## Apply order

Before patches:

1. `repo init` / `repo sync` and pin `common` to `da51e9e59a3c22ef95609bd38cbf50064ae62f45`.
2. Clone KernelSU-Next at `v3.4.2` and symlink:
   `ln -sfn ../../KernelSU-Next/kernel "$TREE/common/drivers/kernelsu"`.
3. Copy the canonical fragment from this repo:
   `cp configs/ksu.fragment "$TREE/common/arch/arm64/configs/ksu.fragment"`.
4. Copy SUSFS sources from `susfs4ksu` @ `c17228c8` into `common/`
   (`fs/susfs.c`, `include/linux/susfs.h`, `include/linux/susfs_def.h`) if you
   prefer applying upstream `50_add_susfs_in_gki-android16-6.12.patch` first;
   otherwise `0002` already includes those files plus the manual fixes.

Then apply:

```bash
cd "$TREE"
patch -p1 < /path/to/Pixel-KernelSU-Next-GKI/patches/0001-common-ksu-fragment-and-wifi-protect-list.patch
patch -p1 < /path/to/Pixel-KernelSU-Next-GKI/patches/0002-common-susfs-gki-6.12.patch
patch -p1 < /path/to/Pixel-KernelSU-Next-GKI/patches/0003-common-stock-banner-pins.patch

cd "$TREE/KernelSU-Next"
patch -p1 < /path/to/Pixel-KernelSU-Next-GKI/patches/0004-kernelsu-next-susfs-bridge-v3.4.2.patch
```

| Patch | What it does |
| --- | --- |
| `0001-…` | Wire `post_defconfig_fragments` to `ksu.fragment`, remove `protected_module_names_list` from `kernel_aarch64` only (Wi-Fi), add `drivers/kernelsu` to `Kconfig`/`Makefile`. |
| `0002-…` | SUSFS v2.4.0 sources + GKI 6.12 hook integration, including manual `task_mmu.c` / `susfs_init` / `KSU_NO_PREINIT` fixes. |
| `0003-…` | Stock uname banner pins (`setlocalversion`, `init/Makefile`, `KBUILD_BUILD_HOST=build-host`). Update these per Android build when the stock banner changes. |
| `0004-…` | KernelSU-Next `v3.4.2` SUSFS bridge (`susfs_gki.c` and syscall-hook adaptations). Upstream `10_enable_susfs_for_ksu.patch` does not apply cleanly to this tag. |

## Do nots

- Do not apply Pixel 10 (`mustang` / 6.6) protected-exports or signing patches here.
- Do not edit `common/init/Kconfig` or `common/modules.bzl` for LTO workarounds;
  build with `--lto=none`.
- Do not leave `*.orig` reject files in the trees.
- Do not install the release LKM or the Pixel 10 `susfs4ksu` v2.3.0 module zip.
- Re-pin banner strings in `0003` (or edit the files directly) when moving to a
  new monthly build; the hard-coded uname and timestamp in this export are for
  `CP4A.261205.008.B2` only.
