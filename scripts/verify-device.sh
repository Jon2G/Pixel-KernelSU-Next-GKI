#!/usr/bin/env bash
set -euo pipefail

# Read-only post-boot verification for Pixel 11 Pro XL (kodiak) GKI builds.
# Usage: [SERIAL=<adb-serial>] [EXPECTED_DEVICE=kodiak] ./scripts/verify-device.sh

SERIAL_ARGS=()
if [[ -n "${SERIAL:-}" ]]; then
  SERIAL_ARGS=(-s "${SERIAL}")
fi
EXPECTED_DEVICE="${EXPECTED_DEVICE:-kodiak}"

adb_cmd() {
  command adb "${SERIAL_ARGS[@]}" "$@" < /dev/null
}

device="$(adb_cmd shell getprop ro.product.device | tr -d '\r')"
echo "device:         ${device} (expected: ${EXPECTED_DEVICE})"
if [[ "${device}" != "${EXPECTED_DEVICE}" ]]; then
  echo "ERROR: connected device '${device}' does not match '${EXPECTED_DEVICE}'" >&2
  exit 1
fi

echo "fingerprint:    $(adb_cmd shell getprop ro.build.fingerprint | tr -d '\r')"
echo "bootloader:     $(adb_cmd shell getprop ro.bootloader | tr -d '\r')"
echo "slot:           $(adb_cmd shell getprop ro.boot.slot_suffix | tr -d '\r')"
echo "boot_completed: $(adb_cmd shell getprop sys.boot_completed | tr -d '\r')"
echo "uname:          $(adb_cmd shell uname -a | tr -d '\r')"
echo "wifi:           $(adb_cmd shell cmd wifi status 2>/dev/null | head -n 2 | tr '\r\n' ' ')"

echo "config.gz check (may be unreadable without root):"
if adb_cmd shell 'zcat /proc/config.gz 2>/dev/null | grep -E "^CONFIG_(KSU|KSU_SUSFS|LTO_NONE|MODULE_SIG_PROTECT_LIST)="' | tr -d '\r'; then
  true
else
  echo "  /proc/config.gz unreadable from shell; verify Working / BUILT-IN (GKI2) in the manager app."
fi
