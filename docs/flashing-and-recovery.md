# Flashing and recovery

## Rules — do not flash

- Never run `flash-all.sh` from a factory zip (it flashes bootloader/radio and runs `fastboot -w update`).
- Never flash the inactive slot, never run `fastboot set_active`, and never flash `vbmeta`.
- Never pass `--disable-verity` or `--disable-verification`.
- Never flash `init_boot`, `vendor_boot`, `vendor_kernel_boot`, bootloader, or radio images for a kernel update. KernelSU-Next is built into the kernel inside **`boot`**.
- Never flash Pixel 10 (`mustang`) images or Pixel 10 `susfs4ksu` (`v2.3.0-R28`) module zips on the Pixel 11 Pro XL (`kodiak`).
- Never flash `kodiak` images on `cubs`, `grizzly`, or `yogi`.

## Update order

1. Install the full Android OTA for the target patch level first (sideload in
   recovery while on stock or a compatible kernel). Do not flash an older
   bootloader image.
   - Reference: the `CP4A.261105.040.D1` OTA switched active slot from `_a` to
     `_b` (`spacecraft-17.4-16729013`).
   - Reference: the `CP4A.261205.008.B2` OTA switched active slot from `_b` to
     `_a` and promoted bootloader to `spacecraft-17.4-16778810` (`Total xfer: 2.00x`, zero wipe).
2. Build and repack the matching kernel (`boot.img`) following
   [build-guide.md](build-guide.md).
3. Test temporarily with `fastboot boot` before writing any partition.
4. Flash **`boot` on the active slot only**.

## Before flashing

- Keep the matching stock `boot.img` saved locally:
  `$WORK_DIR/boot-stock-<build>.img` (extracted from the factory zip for the
  installed build; verify sha256 before flashing).
- Confirm the repacked `new-boot-<build>.img` matches the installed Android
  build, security patch level, and stock `Linux version` banner.
- Record current device state:

  ```bash
  adb shell getprop ro.product.device        # expect: kodiak
  adb shell getprop ro.build.fingerprint
  adb shell getprop ro.boot.slot_suffix      # note active slot (_a or _b)
  adb shell uname -a
  ```

## Flash procedure

### 1. Temporary boot test (no partition write)

```bash
adb reboot bootloader
fastboot boot "$WORK_DIR/new-boot-<build>.img"
```

After boot completes, verify `uname -a` matches stock and check `zcat /proc/config.gz`
for `CONFIG_KSU=y` and `CONFIG_KSU_SUSFS=y` (if `/proc/config.gz` is readable;
otherwise confirm via the KernelSU-Next manager showing `Working` / `BUILT-IN (GKI2)`).

If `uname` matches stock and `CONFIG_KSU` is absent, the device fell back to
the stock kernel — **do not flash**.

### 2. Permanent flash (`boot`, active slot only)

```bash
adb reboot bootloader
fastboot flash boot "$WORK_DIR/new-boot-<build>.img"
fastboot reboot
```

Check the fastboot output confirms only the active slot (`boot_a` or `boot_b`)
was written and the slot did not change.

### 3. Manager APK

Install the matching spoofed KernelSU-Next manager APK (supplied locally):

```bash
adb install -r "$APK_PATH"
```

Open the manager and confirm:

- Status: `Working`
- Mode: `BUILT-IN (GKI2)`
- Kernel version: `v3.4.2 (33355-5)` (for `CP4A.261105.040.D1`)
- SuSFS: `Supported | v2.4.0 (GKI)`
- Hook mode: `Tracepoint`

Note: no userspace SUSFS module is installed on `kodiak`; the reported SUSFS
version comes directly from the kernel.

### 4. Optional userdata wipe (only when explicitly intended)

For a clean setup after flashing a verified `boot` image:

```bash
fastboot -w
fastboot reboot
```

`fastboot -w` erases `userdata` and `metadata` (no `cache` partition exists)
without touching `boot` or changing the active slot. Fastboot may report the
raw filesystem is not auto-formatted; the first Android boot formats it.
Re-enable USB debugging after setup and reinstall the spoofed manager APK.

## Post-boot verification

Run the read-only helper:

```bash
SERIAL=<device-serial> scripts/verify-device.sh
```

Or check manually:

```bash
adb shell uname -a
adb shell getprop sys.boot_completed
adb shell getprop ro.boot.slot_suffix
adb shell getprop ro.build.fingerprint
adb shell cmd wifi status | head -n 2
```

Also verify manually:

- KernelSU-Next manager reports `Working`, `BUILT-IN (GKI2)`, and expected KSU/SUSFS versions.
- Wi-Fi connects. Mobile data on `CP4A.261205.008.B2` is **verified** (`TELCEL` LTE band 66, voice + data `IN_SERVICE` with carrier aggregation on SIM slot 1).
- Note: after a fresh reboot before the first lock-screen unlock (`State: RUNNING_LOCKED`), `am start` on the spoofed manager package may report `Activity class ... does not exist` until Direct Boot is unlocked.
- If using root shell checks: `adb shell` (uid 2000) does not expose `/system/bin/su`; grant root through the manager or check via a granted app / `ksud`.

## Recovery / rollback

Flash the matching stock `boot.img` to the active slot only:

```bash
adb reboot bootloader
fastboot flash boot "$WORK_DIR/boot-stock-cp4a.261205.008.b2.img"
fastboot reboot
```

Do not restore `boot-stock-cp4a.261105.040.d1.img` after upgrading to bootloader `spacecraft-17.4-16778810`. Keep the
previous known-good release asset downloaded before testing a new build.

Bootloop entry when `adb` is unreachable: hold **Power + Volume Down** to enter
`fastboot`, then flash the matching stock `boot.img` on the active slot (see
Recovery below). Whether AshLooper (`AshReXcue`) triggers automatically before
that fallback on `kodiak` is still **unverified**.
