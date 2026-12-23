# Troubleshooting and known issues

## Build errors

| Symptom | Cause | Fix |
| --- | --- | --- |
| `rust_binder.ko` missing; KMI check fails on Rust binder and `ashmem` symbols | `--lto=thin` plus `CONFIG_DEBUG_INFO_BTF=y` disables `CONFIG_RUST` in `common/init/Kconfig` | Build with `--lto=none`. Do not edit `common/init/Kconfig` or `common/modules.bzl`. |
| Link error: undefined `ksu_setup_preinit_file` / `ksu_preinit_handle_post_execveat` | `fs/exec.c` calls preinit hooks absent in KernelSU-Next `v3.4.2` | Define `#define KSU_NO_PREINIT` inside `#ifdef CONFIG_KSU_SUSFS` in `common/fs/exec.c`. |
| `fs/proc/task_mmu.c` patch hunks rejected | `show_smaps_rollup` context mismatch on `f5369e7496cb` | Apply the two rejected hunks manually around the three `smap_gather_stats` calls. |
| `fs/susfs.c` syntax error in `susfs_init` | Stray backslash in upstream patch | Remove the stray backslash in `susfs_init`. |
| `selinux_hide.c` undeclared symbols | Partial hunks from `10_enable_susfs_for_ksu.patch` | Remove failed hunks; keep `ksu_selinux_hide_handle_second_stage` and `_post_fs_data`. |
| `ksud_integration.c` compile errors | Partial hunks from `10_enable_susfs_for_ksu.patch` | Match 6.12 call sites; `ksu_handle_sys_read(unsigned int fd)`. |

## Runtime / hardware issues

### Wi-Fi (and mobile data) missing after flashing rooted `boot`

- **Cause:** `kernel_aarch64` in `common/BUILD.bazel` sets `protected_module_names_list`, turning into `CONFIG_MODULE_SIG_PROTECT_LIST`. Unsigned vendor Wi-Fi modules exporting protected symbols fail to load with `-EACCES`.
- **Fix:** Remove `protected_module_names_list` from `kernel_aarch64` only, rebuild with `--lto=none`, verify `CONFIG_MODULE_SIG_PROTECT_LIST=""`, and reflash `boot`.
- **Status on `CP4A.261105.040.D1`:** Wi-Fi confirmed working. Mobile data not yet tested (no SIM inserted during post-wipe check).

### `adb` drops or prints `error: closed`

- Seen during first boot after `fastboot -w` and briefly twice around USB reconnects.
- Workaround: `adb kill-server && adb start-server && adb reconnect`, or boot into `fastboot` if needed.

### `fastboot -w` raw filesystem notice

- `fastboot -w` may report the raw filesystem is not auto-formatted on `kodiak`; the first Android boot formats `userdata` and `metadata` automatically.

## Modules, KernelSU-Next, and LSPosed

### Modules verified working on `kodiak` (2026-11-14)

Migrated with `scripts/migrate-ksu.sh` (13 modules matching `versionCode` and enabled state):
`AshLooper` (`10.1`), `mountify` (`v2.0.5`), `rezygisk` / Meow Zygisk (`v4`),
`zygisk_lsposed` (`v2.2.1` / `7912`), `tricky_store` (`v1.4.1` / `248`),
`hma_oss_zygisk` (`oss-175`), `duck-toolbox` (`0.2.2-Stable`), `Re-Malwack`
(`v8.2`, keeps `skip_mount`), `deepdoze_enforcer` (`v3.5.2`),
`universal-gms-doze` (`1.9.2`), `tcp_optimiser` (`2.5`),
`BetterKnownInstalled` (`v1.4.0`), `stealthdebug` (`v1.0`).

Do **not** install:

- `susfs4ksu` `v2.3.0-R28` (Pixel 10 module; mismatched with kernel SUSFS `v2.4.0`).

### Known module / LSPosed gotchas

- **AshLooper installer prompts:** all 5 volume-key prompts default to YES on timeout. Prompt 5 dumps `persist`/`efs`/`modem` (IMEI data) to `/sdcard/Download`. Answer prompt 5 with `VOLUMEDOWN` (`scripts/migrate-config/answers.map` automates this).
- **LSPosed zip compression:** uses xz (zip method 95), which `unzip` cannot read. `scripts/migrate-ksu.sh` reads entries with Python `lzma`.
- **`selinux_hide` toggle:** `ksud feature set selinux_hide 1` returns `EAGAIN` ("no backup sepolicy available") when booted with the feature off. Run `ksud feature save` and reboot (`ksu_selinux_hide_running: 1` after reboot).
- **`stealthdebug` ordering:** rewrites `adb`/USB properties every 2 seconds — install last. `adb` still works (`init.svc.adbd` reports `stopped`).
- **LSPosed restored database APK paths:** `system_server` loads modules before `lspd` refreshes paths from the package manager. On the first boot after restoring `modules_config.db`, framework modules fail with "Failed to open APK"; they load normally from the **second** boot onward (`restore lspd` reboots twice).
- **App data SELinux labels:** do **not** run `restorecon -RF` on restored app data — it drops per-app MLS categories (e.g., `c8,c259,...`) and breaks app reads. Copy the data directory's label with `chcon -R` instead.
- **`settings.tar` permissions:** exclude directory entries when tarring `/data/adb` files so extracting does not alter `/data/adb` (`0700`) or module directory permissions.
- **Re-Malwack `hagezi` source:** `hosts/pro.plus.txt` returned 404 upstream; the remaining sources still populate ~3.29M entries.
- **LSPosed app errors seen on both Pixel 10 and Pixel 11 (not kernel bugs):**
  - Pixel Launcher Enhanced throws `NoSuchFieldError` / `NoSuchMethodError` on Pixel Launcher 907.
  - LibrePods fails the "Bluetooth icon handler" hook in Settings.
- **LSPosed scope pruning:** LSPosed drops scopes for apps not installed on the target device (e.g., Reddit under ReVanced Xposed).

### Migration items still open

- Install missing superuser apps if needed (`logfox`, `rk.taskmanager`, Root Explorer, `adbwifi`, Termux) and rerun `profiles --apply`.
- Re-add dropped LSPosed scopes (e.g., Reddit) after installing target apps.
- HMA-OSS rules live in the HMA app's own data and are not copied by `migrate-ksu.sh`.
- Device-bound state (Tricky Store keys/boot hash, `VerifiedBootHash`) must be provisioned per device and never copied across phones.

## OTA survival

An Android OTA replaces `boot` and typically switches active slots (`_a` ↔ `_b`).
Root does **not** survive automatically without reflashing a kernel compiled for
the new patch level:

1. Sideload the full OTA first (keeps userdata; no wipe offered on tested Pixel OTAs).
2. Compile and repack `boot.img` for the new patch level and stock banner.
3. Test with `fastboot boot`, then `fastboot flash boot` on the new active slot.

## Bootloop recovery

1. Hold Power + Volume Down to enter `fastboot` (exact hold timing on `kodiak` not separately timed beyond the usual Pixel combo).
2. Check active slot (`fastboot getvar current-slot`) — do **not** run `set_active`.
3. Flash the matching stock `boot.img` to the active slot:
   ```bash
   fastboot flash boot "$WORK_DIR/boot-stock-<build>.img"
   fastboot reboot
   ```
4. If a module caused the bootloop rather than the kernel, wait for AshLooper or boot to Safe Mode / disable modules under `/data/adb/modules/` before reflashing. AshLooper safe-mode timing on `kodiak` is still **unverified**.
