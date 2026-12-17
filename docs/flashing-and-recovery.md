# Flashing and recovery

## Before flashing

- Back up the current `boot` / `init_boot` images.
- Confirm the build matches the installed Android build and security patch level.
- TODO(owner): exact backup commands used

## Flash

- TODO(owner): exact flashing commands (fastboot / fastbootd / recovery zip)
- TODO(owner): which partitions are touched

## Verify

- TODO(owner): check kernel version in Settings / `uname -a`
- TODO(owner): confirm KernelSU Next manager reports the expected version
- TODO(owner): confirm SUSFS features behave as expected

## Recovery / rollback

- TODO(owner): restore stock images (exact commands)
- TODO(owner): what to do on bootloop (slot handling, vbmeta flags)
- Keep the last known-good release asset downloaded before trying a new build.
