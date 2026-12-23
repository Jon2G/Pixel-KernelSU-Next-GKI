# Build guide

Manual GKI kernel build for the Pixel 11 Pro XL (`kodiak`) with KernelSU-Next
(built-in GKI mode) and SUSFS.

Use placeholders in commands:

- `$WORK_DIR` — ext4 workspace directory (e.g., `./workarea` on a fast local disk)
- `$TREE` — `$WORK_DIR/gki-kodiak` (repo checkout)
- `$OUT_DIR` — `$WORK_DIR/gki-kodiak-out` (Bazel/Kleaf output directory on ext4)

## Environment

Verified host setup for the `CP4A.261105.040.D1` build:

| Component | Version / Detail |
| --- | --- |
| Host OS | Ubuntu 26.04.1 LTS (`x86_64`) |
| Python | `3.14.4` |
| `adb` / `fastboot` | `34.0.5-debian` (`/usr/lib/android-sdk/platform-tools`) |
| `repo` launcher | `repo` v2.71 (cached in `.repo/repo/`; not currently on `$PATH` — TODO: confirm install method/package used) |
| Build system | Kleaf (`tools/bazel` symlink to `build/kernel/kleaf/bazel.sh`) |
| Boot unpack/repack | `magiskboot` — TODO: confirm source/version and install path (`magiskboot` is not currently on `$PATH`) |
| Extra CLI tools | `git`, `jq`, `curl`, `zip`, `tar`, `sha256sum`, `rg` (ripgrep), `python3` (with `lzma`, `sqlite3`) |

TODO: document the exact `apt install` package list used on a fresh Ubuntu host
for Kleaf and helper scripts.

### Prebuilt toolchains (fetched by `repo sync`)

| Toolchain | Tree path | Pinned version |
| --- | --- | --- |
| Clang / LLVM | `prebuilts/clang/host/linux-x86/clang-r536225` | `Android (14043575, +pgo, +bolt, +lto, +mlgo, based on r536225) clang version 19.0.1` (`llvm-project b3a530ec6537146650e42be89f1089e9a3588460`) |
| Rust | `prebuilts/rust/linux-x86/` | `1.82.0` / `1.82.0.p1` / `1.82.0.p2` / `1.83.0` (exact selection controlled by Kleaf) |
| Android NDK | `prebuilts/ndk-r26` | `Pkg.Revision = 26.2.11394342` |
| JDK | `prebuilts/jdk/jdk11` | JDK 11 (from manifest) |
| `mkbootimg` | `tools/mkbootimg` | from manifest |

`prebuilts/clang/host/linux-x86/` also contains `clang-r547379` from the sync;
the stock `CP4A.261105.040.D1` banner matches `clang-r536225` (`14043575`).

## Sources (CP4A.261105.040.D1)

| Item | Value |
| --- | --- |
| Android build | `CP4A.261105.040.D1` / incremental `16731845` |
| Fingerprint | `google/kodiak/kodiak:17/CP4A.261105.040.D1/16731845:user/release-keys` |
| Security patch level | `2026-11-05` |
| Bootloader | `spacecraft-17.4-16729013` |
| GKI manifest | `common-android16-6.12-sp` (`https://android.googlesource.com/kernel/manifest` — TODO: confirm exact `repo init -u` URL) |
| `kernel/common` | `f5369e7496cb231d2b41cbca078b8b69160ac22d` (pinned, not branch tip) |
| Stock `uname -r` | `6.12.81-android16-6-gf5369e7496cb-ab16467452-4k` |
| Stock banner | `#1 SMP PREEMPT Tue Sep 29 05:42:29 UTC 2026` (`kleaf@build-host`) |
| KernelSU-Next | `https://github.com/KernelSU-Next/KernelSU-Next.git` tag `v3.4.2` (`4c706b59`), commit count `3355`, version **`33355`**, UAPI `5` |
| SUSFS | `https://gitlab.com/simonpunk/susfs4ksu.git` branch `gki-android16-6.12-dev` @ `c17228c8`, `SUSFS_VERSION` **`v2.4.0`** |
| Manager APK | `KernelSU_Next_v3.4.2-spoofed_33355-release.apk` (supplied locally) |
| Manager cert | size `0x3e6`, sha256 `79e590113c4c4c0c222978e413a5faa801666957b1212a328e46c00c69821bf7` |

Do not use October `kodiak` images if your bootloader is already on
`spacecraft-17.4-16729013`; October images ship an older bootloader
(`spacecraft-17.4-16262255`).

## Step-by-step build

### 1. Prepare workspace and sync GKI sources

Keep `out/` on an ext4 filesystem (symlinked outside the repo tree if needed).

```bash
mkdir -p "$TREE" "$OUT_DIR" "$WORK_DIR/kodiak-src"
ln -sfn "$OUT_DIR" "$TREE/out"
cd "$TREE"

# TODO: verify exact repo init URL used for common-android16-6.12-sp
repo init -u https://android.googlesource.com/kernel/manifest -b common-android16-6.12-sp
repo sync -c -j4

# Pin kernel/common to the exact stock commit (not branch tip)
git -C common checkout f5369e7496cb231d2b41cbca078b8b69160ac22d
```

### 2. Fetch KernelSU-Next and SUSFS

```bash
git clone https://github.com/KernelSU-Next/KernelSU-Next.git "$TREE/KernelSU-Next"
git -C "$TREE/KernelSU-Next" checkout v3.4.2   # 4c706b59

git clone -b gki-android16-6.12-dev https://gitlab.com/simonpunk/susfs4ksu.git "$WORK_DIR/kodiak-src/susfs4ksu"
git -C "$WORK_DIR/kodiak-src/susfs4ksu" checkout c17228c8
```

### 3. Link KernelSU-Next into the kernel tree

```bash
ln -sfn ../../KernelSU-Next/kernel "$TREE/common/drivers/kernelsu"
```

### 4. Apply config fragment, local patches, and identity pins

Follow [patches-and-config.md](patches-and-config.md) in full:

1. Copy `configs/ksu.fragment` to `$TREE/common/arch/arm64/configs/ksu.fragment`.
2. Wire `post_defconfig_fragments = ["arch/arm64/configs/ksu.fragment"]` on
   `kernel_aarch64` in `common/BUILD.bazel` and remove
   `protected_module_names_list = ":gki_aarch64_protected_module_names"` from
   `kernel_aarch64` only.
3. Add `source "drivers/kernelsu/Kconfig"` to `common/drivers/Kconfig` and
   `obj-$(CONFIG_KSU) += kernelsu/` to `common/drivers/Makefile`.
4. Copy SUSFS sources (`fs/susfs.c`, `include/linux/susfs.h`,
   `include/linux/susfs_def.h`), apply `50_add_susfs_in_gki-android16-6.12.patch`,
   resolve the two `show_smaps_rollup` hunks in `fs/proc/task_mmu.c`, remove the
   stray backslash in `susfs_init` (`fs/susfs.c`), and define `KSU_NO_PREINIT`
   in `fs/exec.c`.
5. Integrate KernelSU-Next SUSFS glue (`kernel/feature/susfs_gki.c` and the
   adaptations listed in [patches-and-config.md](patches-and-config.md)) — the
   upstream `10_enable_susfs_for_ksu.patch` does not apply cleanly onto `v3.4.2`.
6. Pin the stock `Linux version` banner and build host in
   `common/scripts/setlocalversion`, `common/init/Makefile`, and
   `build/kernel/kleaf/impl/kernel_env.bzl`.

### 5. Build with Kleaf

```bash
cd "$TREE"
tools/bazel run --config=fast --lto=none --config=stamp //common:kernel_aarch64_dist
```

Why `--lto=none` is mandatory: the stock config uses `CONFIG_LTO_NONE=y`.
Building with `--lto=thin` enables `LTO` alongside `CONFIG_DEBUG_INFO_BTF=y`,
which disables `CONFIG_RUST` (`common/init/Kconfig`:
`depends on !DEBUG_INFO_BTF || (PAHOLE_HAS_LANG_EXCLUDE && !LTO)`). Without Rust,
`ashmem` and `rust_binder.ko` disappear and the KMI check fails.

Expected outputs in `$OUT_DIR/kernel_aarch64/dist/`:

- `Image` (raw arm64 kernel image; `CP4A.261105.040.D1` Wi-Fi build size: `42838528` bytes, sha256 `ac47d51eea1311cef1b652e56862a2f41ce1028a4e047f948dc6bd51119bd65d`)
- `Image.gz`, `Image.lz4`
- `boot.img`, `boot-gz.img`, `boot-lz4.img`
- `abi_symbollist`, `abi_symbollist.raw`, `System.map`, `*.ko`
- `kernel_aarch64_kmi_symbol_list_violations_checked`, `kmi_symbol_list_strict_mode_checked`

During Kbuild, confirm output reports KernelSU-Next version `33355`, tag
`v3.4.2`, manager hash `79e59011…`, and `SUSFS_VERSION: v2.4.0`.

### 6. Repack onto the stock `boot.img`

Extract `boot.img` from the matching factory zip (`CP4A.261105.040.D1` stock
`boot.img` sha256: `a4a92cfb6f37866c939c523f5e15ca729ce5ab80874daff82e7f92194ce42c66`)
and save it as `$WORK_DIR/boot-stock-<build>.img`.

Repack the stock image with the built `Image`, preserving the stock header and
vbmeta tail (`HEADER_VER 4`, `lz4_legacy`, ramdisk size `0`).

TODO: paste the exact `magiskboot unpack` / replace `kernel` / `magiskboot repack`
commands used locally (and verify header fields with `unpack_bootimg` or
`magiskboot unpack` output).

Expected result for `CP4A.261105.040.D1`:

- Output artifact: `$WORK_DIR/new-boot-cp4a.261105.040.d1.img` (`67108864` bytes)
- sha256: `9ee0443911169c60ad8d0ef7955034e236649bd077bba872e79cc585f887d876`

## Verification before flashing

1. Confirm the unpacked `Linux version` string inside the repacked `boot.img`
   matches the stock phone exactly (including trailing newline,
   `ab16467452`, `kleaf@build-host`, and `Tue Sep 29 05:42:29 UTC 2026`).
2. Confirm the built config includes:
   - `CONFIG_KSU=y`
   - `CONFIG_KSU_SUSFS=y`
   - `CONFIG_LTO_NONE=y`
   - `CONFIG_MODULE_SIG_PROTECT_LIST=""`
   (TODO: record exact command used to inspect config inside `Image`, e.g.
   `common/scripts/extract-ikconfig "$OUT_DIR/kernel_aarch64/dist/Image"`.)
3. Record `sha256sum` of stock `boot.img`, built `Image`, and repacked
   `new-boot-*.img` before copying to release assets or flashing.
4. No custom AVB signing key is used when repacking `boot.img`; the stock vbmeta
   tail is preserved as-is. TODO: confirm no additional signing step is run.
