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
| `repo` launcher | Google `repo` wrapper installed at `$HOME/.bin/repo` (also caches under `.repo/repo/`). Put `$HOME/.bin` on `$PATH`. |
| Build system | Kleaf (`tools/bazel` symlink to `build/kernel/kleaf/bazel.sh`) |
| Boot unpack/repack | `magiskboot` at `$HOME/.bin/magiskboot` (ELF x86-64, statically linked; extracted from Magisk's `libmagiskboot.so` / MagiskBoot binary). Put `$HOME/.bin` on `$PATH`. |
| Extra CLI tools | `git`, `jq`, `curl`, `zip`, `tar`, `sha256sum`, `rg` (ripgrep), `python3` (with `lzma`, `sqlite3`) |

Minimal host packages verified for the helper scripts and platform tools on Ubuntu:

```bash
sudo apt install adb fastboot git jq curl zip python3 ripgrep
```

`adb` / `fastboot` come from the `adb` and `fastboot` packages (Debian/Ubuntu
`34.0.5`). Install Google's `repo` launcher into `$HOME/.bin/repo` (official
bootstrap from `https://storage.googleapis.com/git-repo-downloads/repo`).
Obtain `magiskboot` from a Magisk release (copy MagiskBoot / extract
`libmagiskboot.so` for your host arch) and install it as
`$HOME/.bin/magiskboot`.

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

## Sources (`CP4A.261205.008.B2` — current)

| Item | Value |
| --- | --- |
| Android build | `CP4A.261205.008.B2` / incremental `16937301` |
| Fingerprint | `google/kodiak/kodiak:17/CP4A.261205.008.B2/16937301:user/release-keys` |
| Security patch level | `2026-12-05` |
| Bootloader | `spacecraft-17.4-16778810` |
| Radio | `a900a-QPR_261007-261007-M-16537144` |
| GKI manifest | `common-android16-6.12-sp` (`repo init -u https://android.googlesource.com/kernel/manifest -b common-android16-6.12-sp`) |
| `kernel/common` | `da51e9e59a3c22ef95609bd38cbf50064ae62f45` (pinned, not branch tip) |
| Stock `uname -r` | `6.12.81-android16-6-gda51e9e59a3c-ab16583845-4k` |
| Stock banner | `#1 SMP PREEMPT Tue Oct 13 03:15:38 UTC 2026` (`kleaf@build-host`) |
| KernelSU-Next | `https://github.com/KernelSU-Next/KernelSU-Next.git` tag `v3.4.2` (`4c706b5938665866ebe16944a481a7b91e3396af`), commit count `3355`, version **`33355`**, UAPI `5` |
| SUSFS | `https://gitlab.com/simonpunk/susfs4ksu.git` branch `gki-android16-6.12-dev` @ `c17228c8`, `SUSFS_VERSION` **`v2.4.0`** |
| Manager APK | `KernelSU_Next_v3.4.2-spoofed_33355-release.apk` (supplied locally) |
| Manager cert | size `0x3e6`, sha256 `79e590113c4c4c0c222978e413a5faa801666957b1212a328e46c00c69821bf7` |

Do not use October (`spacecraft-17.4-16262255`) or November (`spacecraft-17.4-16729013`) `kodiak` images if your bootloader is already on `spacecraft-17.4-16778810`.

Previous `CP4A.261105.040.D1` pins (for reference): `kernel/common` `f5369e7496cb231d2b41cbca078b8b69160ac22d`, `uname -r` `6.12.81-android16-6-gf5369e7496cb-ab16467452-4k`, `#1 SMP PREEMPT Tue Sep 29 05:42:29 UTC 2026`. Only 6 upstream files changed between `f5369e7496cb` and `da51e9e59a3c` (none overlapping KSU/SUSFS patches).

## Step-by-step build

### 1. Prepare workspace and sync GKI sources

Keep `out/` on an ext4 filesystem (symlinked outside the repo tree if needed).

```bash
mkdir -p "$TREE" "$OUT_DIR" "$WORK_DIR/kodiak-src"
ln -sfn "$OUT_DIR" "$TREE/out"
cd "$TREE"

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
vbmeta tail. Verified `magiskboot unpack` fields for `CP4A.261105.040.D1`
stock `boot.img`:

```text
HEADER_VER      [4]
KERNEL_SZ       [20435119]   # stock; repacked kernel is larger
RAMDISK_SZ      [0]
PAGESIZE        [4096]
CMDLINE         []
KERNEL_FMT      [lz4_legacy]
VBMETA                       # ASN.1 warning from magiskboot is expected; leave the tail alone
```

Exact unpack / replace / repack flow (reproduces sha256
`9ee0443911169c60ad8d0ef7955034e236649bd077bba872e79cc585f887d876`):

```bash
export PATH="$HOME/.bin:$PATH"
STOCK="$WORK_DIR/boot-stock-cp4a.261105.040.d1.img"
IMAGE="$OUT_DIR/kernel_aarch64/dist/Image"
OUT="$WORK_DIR/new-boot-cp4a.261105.040.d1.img"
WORKDIR="$WORK_DIR/boot-repack"
rm -rf "$WORKDIR" && mkdir -p "$WORKDIR" && cd "$WORKDIR"

magiskboot unpack "$STOCK"
# Produces a decompressed `kernel` file (no separate ramdisk when RAMDISK_SZ is 0).
cp "$IMAGE" kernel
magiskboot repack "$STOCK" "$OUT"
# No extra AVB signing step: magiskboot keeps the stock vbmeta tail as-is.
```

Expected result for `CP4A.261105.040.D1`:

- Output artifact: `$WORK_DIR/new-boot-cp4a.261105.040.d1.img` (`67108864` bytes)
- sha256: `9ee0443911169c60ad8d0ef7955034e236649bd077bba872e79cc585f887d876`
- Unpacked `kernel` inside the repacked image matches
  `$OUT_DIR/kernel_aarch64/dist/Image` (`42838528` bytes, sha256
  `ac47d51eea1311cef1b652e56862a2f41ce1028a4e047f948dc6bd51119bd65d`)

## Verification before flashing

1. Confirm the unpacked `Linux version` string inside the repacked `boot.img`
   matches the stock phone exactly (including trailing newline,
   `ab16467452`, `kleaf@build-host`, and `Tue Sep 29 05:42:29 UTC 2026`):

   ```bash
   cd "$WORKDIR"
   magiskboot unpack "$OUT"
   strings kernel | grep '^Linux version'
   ```

2. Confirm the built config includes `CONFIG_KSU=y`, `CONFIG_KSU_SUSFS=y`,
   `CONFIG_LTO_NONE=y`, and `CONFIG_MODULE_SIG_PROTECT_LIST=""`:

   ```bash
   "$TREE/common/scripts/extract-ikconfig" "$OUT_DIR/kernel_aarch64/dist/Image" \
     | grep -E 'CONFIG_KSU|CONFIG_LTO_NONE|CONFIG_MODULE_SIG_PROTECT_LIST'
   ```

3. Record `sha256sum` of stock `boot.img`, built `Image`, and repacked
   `new-boot-*.img` before copying to release assets or flashing.
4. No custom AVB signing key is used when repacking `boot.img`; the stock vbmeta
   tail is preserved by `magiskboot repack` (do not resign or strip it).
