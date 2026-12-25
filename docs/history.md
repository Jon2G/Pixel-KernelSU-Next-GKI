# Build history

Newest first. Release assets are attached to GitHub Releases under
`v<kernel>-ksu<version>-susfs<version>` — no binaries are committed to git.

## Pixel 11 Pro XL (`kodiak`)

| Date | Android build / SPL | Kernel | KSU-Next | SUSFS | Status | Artifact / sha256 | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-12-25 | `CP4A.261205.008.B2` (`2026-12-05`) | `6.12.81-android16-6-gda51e9e59a3c-ab16583845-4k` | `v3.4.2` (`33355`, UAPI `5`) | `v2.4.0` (`c17228c8`) | **Currently flashed (`boot_a`) — Wi-Fi + TELCEL LTE working** | `$WORK_DIR/new-boot-cp4a.261205.008.b2.img`<br>`10cd4bf9ab92b9e24618008dbd994f2288ec44f33533676671a02931d5c8c49b`<br>(`Image`: `017585e44fbb6693814e91769e2602ccfeba66a9297caad12e8431eb1effe006`) | Bootloader `spacecraft-17.4-16778810`; `kernel/common` `da51e9e59a3c22ef95609bd38cbf50064ae62f45`; `--lto=none`, `CONFIG_MODULE_SIG_PROTECT_LIST=""`, non-wiping full OTA sideload (`_b` → `_a`). 19 KSU modules + 12 Vector/LSPosed modules intact; `susfs4ksu v2.4.0-R28` active. |
| 2026-11-14 | `CP4A.261105.040.D1` (`2026-11-05`) | `6.12.81-android16-6-gf5369e7496cb-ab16467452-4k` | `v3.4.2` (`33355`, UAPI `5`) | `v2.4.0` (`c17228c8`) | Superseded by Dec 2026 build (`boot_b`) | `$WORK_DIR/new-boot-cp4a.261105.040.d1.img`<br>`9ee0443911169c60ad8d0ef7955034e236649bd077bba872e79cc585f887d876`<br>(`Image`: `ac47d51eea1311cef1b652e56862a2f41ce1028a4e047f948dc6bd51119bd65d`) | Removed `protected_module_names_list` from `kernel_aarch64` (`CONFIG_MODULE_SIG_PROTECT_LIST=""`) to fix unsigned vendor Wi-Fi modules. `--lto=none`. Bootloader was `spacecraft-17.4-16729013`. |
| 2026-11-13 | `CP4A.261105.040.D1` (`2026-11-05`) | `6.12.81-android16-6-gf5369e7496cb-ab16467452-4k` | `v3.4.2` (`33355`, UAPI `5`) | `v2.4.0` (`c17228c8`) | Superseded (overwritten by Wi-Fi build) | Written to same path `$WORK_DIR/new-boot-cp4a.261105.040.d1.img` before rebuild | Initial rooted `kodiak` build with `protected_module_names_list` still set; root worked, but Wi-Fi/mobile data failed to load vendor modules. To reproduce, restore `protected_module_names_list` on `kernel_aarch64`. |

Stock restore image kept locally (never commit):

- **Current (Dec, valid for `spacecraft-17.4-16778810`):** `$WORK_DIR/boot-stock-cp4a.261205.008.b2.img` (`9e1908aa1b75233994ddc94359dae36aac70d1de0e4ae9c2c0413e154647ce3b`)
- Prior (Nov, invalid after Dec bootloader update): `$WORK_DIR/boot-stock-cp4a.261105.040.d1.img` (`a4a92cfb6f37866c939c523f5e15ca729ce5ab80874daff82e7f92194ce42c66`)

Suggested GitHub Release tag for the active build:
`v6.12.81-ksu3.4.2-susfs2.4.0-cp4a.261205.008.b2` (disambiguates from Nov `CP4A.261105.040.D1` because kernel version, KSU-Next, and SUSFS versions are unchanged; upload `new-boot-cp4a.261205.008.b2.img` and its `.sha256` after approval).

## Earlier Pixel 10 Pro XL (`mustang`) reference builds

These builds are for a **different device (`mustang`, kernel 6.6)** and must
**not** be flashed on `kodiak`. Recorded only for provenance and migration
context:

| Date | Android build / SPL | Kernel | KSU-Next | SUSFS | Local artifact path | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-10-18 | `CP3A.261005.005` (`2026-10-05`) | `6.6.127-android15-8-g91d825611104-ab16252310-4k` | `v3.4.2` (`33355`, UAPI `5`) | `v2.3.0` (`bd3a350`) | `$WORK_DIR/new-boot-cp3a.261005.005.img` | Restored to stock October boot + wiped on `2026-11-14` (`boot-stock-cp3a.261005.005.img`, sha256 `72eeba68…`). |
| 2026-09-21 | `CP3A.260905.009` (`2026-09-05`) | `6.6.127-android15-8-gd00dbafe5604-ab16030312-4k` | `v3.4.0` (`dev-susfs` @ `b82da381`, `33299`, UAPI `4`) | `v2.3.0` (`f2f0985`) | `$WORK_DIR/new-boot-cp3a.img` | Manager `v3.4.0-spoofed` (`33294`), `susfs4ksu` `v2.3.0-R28`. Superseded by October build. |
| 2026-08-17 | TODO: confirm build | `6.6.118-android15-8-maybe-dirty` | TODO (`v3.3.0`?) | TODO | `PixelCustomKernel/gki-work/android-kernel-aug/boot.img` | Marked do-not-flash. Used `sig_ok = true` bypass in `kernel/module/{main,signing}.c`. |

TODO: confirm if any pre-November `kodiak` builds existed before `2026-11-13`.
