# Patches and configuration

## KernelSU-Next

- Integration mode: built-in GKI2 (`drivers/kernelsu -> ../../KernelSU-Next/kernel`)
- Upstream tag: `v3.4.2` (`4c706b59`), commit count `3355`, version code `33355`, UAPI `5`
- Do not install the standalone release LKM (`aarch64_android16-6.12_kernelsu.ko`).
- Do not check out `dev-susfs` tip without confirming UAPI compatibility with the manager APK.

## SUSFS

- Upstream repo: `https://gitlab.com/simonpunk/susfs4ksu.git`
- Branch / commit: `gki-android16-6.12-dev` @ `c17228c8` (`64f93f0` also checked on Dec 25 — carries a 1,597-line `10_enable_susfs_for_ksu.patch` sync with Dec 13 `tiann/KernelSU` ahead of KernelSU-Next `v3.4.2`, so held at `c17228c8` until the next KernelSU-Next release)
- `SUSFS_VERSION`: `v2.4.0` (compiled into `fs/susfs.c` / `include/linux/susfs.h`)
- Do **not** install the Pixel 10 userspace `susfs4ksu` module zip (`v2.3.0-R28`) on `kodiak`. On `CP4A.261205.008.B2`, `susfs4ksu` `v2.4.0-R28` (`versionCode=105002028`) is installed and active (`status: ✅ SuS ඞ`).

## Kernel configuration

Base defconfig: `common/arch/arm64/configs/gki_defconfig` (not edited directly).

Fragment: [`configs/ksu.fragment`](../configs/ksu.fragment), copied to
`common/arch/arm64/configs/ksu.fragment` and wired on `kernel_aarch64` via
`post_defconfig_fragments` in `common/BUILD.bazel`.

| Option | Value | Reason |
| --- | --- | --- |
| `CONFIG_KSU` | `y` | Built-in KernelSU-Next (GKI2) |
| `CONFIG_KSU_SUSFS` | `y` | Enable SUSFS core support |
| `CONFIG_KSU_SUSFS_SUS_PATH` | `y` | Hide configured paths from targeted processes |
| `CONFIG_KSU_SUSFS_SUS_MOUNT` | `y` | Hide configured mounts |
| `CONFIG_KSU_SUSFS_SUS_KSTAT` | `y` | Spoof `stat`/`kstat` metadata |
| `CONFIG_KSU_SUSFS_SPOOF_UNAME` | `y` | Runtime `uname` spoofing support |
| `CONFIG_KSU_SUSFS_ENABLE_LOG` | `y` | Kernel SUSFS debug logging |
| `CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS` | `y` | Hide KernelSU/SUSFS symbols from `/proc/kallsyms` |
| `CONFIG_KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG` | `y` | Spoof cmdline/bootconfig entries |
| `CONFIG_KSU_SUSFS_OPEN_REDIRECT` | `y` | Redirect opens for configured paths |
| `CONFIG_KSU_SUSFS_SUS_MAP` | `y` | Hide configured memory mappings |
| `CONFIG_KSU_SUSFS_PRIORITY_UID_FILTER` | `y` | Priority UID filtering support in SUSFS `v2.4.0` |

Key build-time config invariants (not set in `ksu.fragment`):

| Option | Expected value | Reason |
| --- | --- | --- |
| `CONFIG_LTO_NONE` | `y` | Matches stock; required so `CONFIG_RUST` stays enabled with `CONFIG_DEBUG_INFO_BTF=y` |
| `CONFIG_MODULE_SIG_PROTECT_LIST` | `""` | Removing `protected_module_names_list` lets unsigned vendor Wi-Fi modules load |

## Local patches and tree modifications

No commits are made on top of the pinned upstream trees; all changes live in
the working trees.

### `common/BUILD.bazel` (`kernel_aarch64` target only)

```diff
     defconfig = "arch/arm64/configs/gki_defconfig",
+    post_defconfig_fragments = ["arch/arm64/configs/ksu.fragment"],
...
     module_implicit_outs = get_gki_modules_list("arm64") + get_kunit_modules_list("arm64"),
-    protected_module_names_list = ":gki_aarch64_protected_module_names",
     system_dlkm_extra_archive_files = [":generate_gki_module_info_arm64"],
```

Removing `protected_module_names_list` fixes Wi-Fi (and prevents `-EACCES` on
unsigned vendor network modules exporting protected symbols). Leave other
targets (`kernel_aarch64_16k`, `kernel_aarch64_autofdo`, etc.) unchanged.

### `common/drivers/Kconfig`, `common/drivers/Makefile`, `common/fs/Makefile`

- `drivers/Kconfig`: append `source "drivers/kernelsu/Kconfig"` inside the menu.
- `drivers/Makefile`: append `obj-$(CONFIG_KSU) += kernelsu/`.
- `fs/Makefile`: add `obj-$(CONFIG_KSU_SUSFS) += susfs.o`.

### Stock banner / identity pins

Update per Android build to match the stock phone's `uname -a` (values below are for **`CP4A.261205.008.B2`**):

- `common/scripts/setlocalversion`: hardcode final output line:
  ```sh
  echo "6.12.81-android16-6-gda51e9e59a3c-ab16583845-4k"
  ```
- `common/init/Makefile`:
  ```make
  build-version = 1
  build-timestamp = Tue Oct 13 03:15:38 UTC 2026
  ```
- `build/kernel/kleaf/impl/kernel_env.bzl`: add next to `KBUILD_BUILD_USER=kleaf`:
  ```sh
  export KBUILD_BUILD_HOST=build-host
  ```

### SUSFS kernel patch (`50_add_susfs_in_gki-android16-6.12.patch`)

Files touched in `common/` include `block/ioprio.c`, `drivers/input/input.c`,
`fs/exec.c`, `fs/namei.c`, `fs/namespace.c`, `fs/notify/fdinfo.c`, `fs/open.c`,
`fs/proc/{base,bootconfig,fd,task_mmu}.c`, `fs/proc_namespace.c`,
`fs/read_write.c`, `fs/readdir.c`, `fs/stat.c`, `fs/statfs.c`, `fs/super.c`,
`kernel/{kallsyms,reboot,sys}.c`, `mm/memory.c`, and
`security/selinux/{avc,hooks,selinuxfs,ss/services,status}.c`, plus untracked
`fs/susfs.c`, `include/linux/susfs.h`, and `include/linux/susfs_def.h`.

Manual fixes required on `f5369e7496cb`:

1. **`common/fs/proc/task_mmu.c`:** apply the two rejected `show_smaps_rollup`
   hunks by hand around the three `smap_gather_stats` calls.
2. **`common/fs/susfs.c`:** remove the stray backslash in `susfs_init`.
3. **`common/fs/exec.c`:** define `#define KSU_NO_PREINIT` inside the
   `#ifdef CONFIG_KSU_SUSFS` block because KernelSU-Next `v3.4.2` has no
   preinit implementation (`ksu_setup_preinit_file` /
   `ksu_preinit_handle_post_execveat` do not exist).

### KernelSU-Next `v3.4.2` bridge adaptations

Upstream `10_enable_susfs_for_ksu.patch` does not apply cleanly onto `v3.4.2`
because `v3.4.2` uses the syscall-hook manager layout. Local working-tree edits
in `KernelSU-Next/kernel/`:

- **`kernel/Kbuild`:** add `kernelsu-objs += feature/susfs_gki.o`; remove
  `CONFIG_KSU_X86_PATCH_SYSCALL_DISPATCHER` block.
- **`kernel/Makefile`:** add `SUSFS_VERSION` detection/logging block reading
  `$(srctree)/include/linux/susfs.h`.
- **`kernel/feature/susfs_gki.c` (new):** inline handlers called by the GKI
  SUSFS hooks.
- **`kernel/supercall/supercall.h` / `supercall.c`:** export and wire
  `int ksu_supercall_reboot_handler(void __user **arg);` so fd install runs
  from the GKI reboot path rather than double-handling in the kprobe.
- **`kernel/feature/sucompat.c`:** keep `pt_regs` sucompat functions; rename
  execveat wrapper to `ksu_handle_execveat_sucompat_regs`; keep
  `ksu_su_compat_enabled` as a static key.
- **`kernel/hook/setuid_hook.c`:** keep 2-arg `ksu_handle_setresuid_post`.
- **`kernel/feature/selinux_hide.c`:** drop failed patch hunks; retain
  `ksu_selinux_hide_handle_second_stage` and `_post_fs_data`.
- **`kernel/runtime/ksud_integration.c`:** rewrite broken partial hunks to
  match the 6.12 call sites; align `ksu_handle_sys_read(unsigned int fd)`.
- **`ksu_late_loaded`:** restored; `ksu_app_profile_init`: not restored.

Reviewed `.patch` files live in [`patches/`](../patches/) (apply order and base
commits in [`patches/README.md`](../patches/README.md)):

1. `0001-common-ksu-fragment-and-wifi-protect-list.patch`
2. `0002-common-susfs-gki-6.12.patch`
3. `0003-common-stock-banner-pins.patch`
4. `0004-kernelsu-next-susfs-bridge-v3.4.2.patch`

Copy [`configs/ksu.fragment`](../configs/ksu.fragment) into
`common/arch/arm64/configs/ksu.fragment` before applying `0001` (the fragment
file itself is not embedded in the patch).

### Files intentionally left unchanged

- `common/init/Kconfig` and `common/modules.bzl` — editing them to work around
  `--lto=thin` was tried and reverted; build with `--lto=none` instead.

### Historical Pixel 10 (`mustang`, kernel 6.6) differences

Kept for reference only; do not apply blindly to `kodiak`:

- Used `android/abi_gki_protected_exports_aarch64` / `protected_exports_list`
  instead of `protected_module_names_list` (or on August 6.6, forced `sig_ok = true`
  in `kernel/module/{main,signing}.c`).
- On `6.6.127` September (`dev-susfs`), `static` was removed from
  `security_*_with_policy` declarations in `selinux_hide.c`. On October `v3.4.2`,
  the GKI patch switched to `my_security_*` in `security/selinux/ss/services.c`.
