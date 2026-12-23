# OTA update procedure: back to stock, update, re-flash

How to take a monthly OTA (or a major Android update) on the Pixel 11 Pro XL
while running a custom KernelSU Next GKI + SUSFS kernel, without losing root
permanently or breaking the update.

## Golden rule

**Install the OTA first, then compile/flash the kernel for the new patch
level.** Flashing a new kernel before the OTA is wasted work: the OTA
overwrites the boot partitions and returns the device to the stock kernel.

## Before you start

- Note your current build number (Settings > About phone > Build number) and
  the kernel currently flashed (`uname -r`).
- Download the factory image that **exactly matches your current build** from
  Google's factory images page. You need its stock partition images:
  `boot.img`, `init_boot.img`, `vendor_boot.img`, and `vbmeta.img`
  (inside the nested `image-<device>-<build>.zip`).
- Back up anything you cannot lose. This procedure does not wipe data, but a
  bad flash can force one.
- Charge the phone above 50%.

## 1. Restore the stock boot partitions

The OTA checks the partitions it is about to patch. A custom kernel in
`boot`/`init_boot` makes the incremental OTA fail verification, so restore
the stock images of your **current** build first:

```sh
adb reboot bootloader
fastboot flash boot boot.img
fastboot flash init_boot init_boot.img
fastboot flash vendor_boot vendor_boot.img
fastboot flash vbmeta vbmeta.img
fastboot reboot
```

Notes:

- Flash the images from the factory package of the build you are currently
  running, not the new one.
- Do **not** use `--disable-verity --disable-verification` unless your setup
  explicitly requires it; changing vbmeta flags can force a data wipe on the
  next boot.
- After rebooting you are on the stock kernel: root and KernelSU modules are
  inactive. That is expected and temporary. Apps that check root will see a
  clean device until step 3.

If you kept the stock images from when you first flashed, you can reuse
those instead of downloading the factory image again, as long as they match
the current build.

## 2. Install the OTA

- Settings > System > Software updates > Check for update, download and
  install. Let it finish and reboot on its own.
- Alternatively, sideload the full OTA package from recovery:
  `adb sideload <ota>.zip`. The full OTA also works over a modified boot
  partition in many cases, but restoring stock first (step 1) is the safe,
  predictable path.
- After the reboot, confirm the new build number and patch level in
  Settings > About phone.

## 3. Compile and flash the kernel for the new patch level

- Build the KernelSU Next GKI + SUSFS kernel matching the **new** patch
  level (see `build-guide.md`).
- Flash it following `flashing-and-recovery.md`.
- Verify after boot:
  - `uname -r` shows the new kernel.
  - KernelSU Next manager reports working root and the expected SUSFS
    version.
  - Modules load again; re-enable anything you disabled before the OTA.

## If something goes wrong

- **OTA fails verification:** a partition is still modified. Re-flash the
  stock `boot`, `init_boot`, `vendor_boot`, and `vbmeta` of your current
  build (step 1) and retry. If it still fails, sideload the full OTA.
- **Bootloop after flashing the new kernel:** the kernel does not match the
  new patch level/KMI. Boot to bootloader and re-flash the stock images of
  the **new** build from its factory image, then rebuild with the correct
  sources.
- **Root missing after OTA:** expected until step 3 is done; the OTA
  restored the stock kernel.

## Checklist

- [ ] Current build number noted
- [ ] Stock images of current build downloaded
- [ ] Stock `boot` / `init_boot` / `vendor_boot` / `vbmeta` restored
- [ ] OTA installed, new build/patch level confirmed
- [ ] Kernel compiled for the new patch level
- [ ] Kernel flashed, root + SUSFS verified
