#!/usr/bin/env bash
# Migrate KernelSU-Next modules, settings, and app profiles from the Pixel 10 to the Pixel 11.
# Export SRC_SERIAL and DST_SERIAL (and optionally SRC_DEVICE/DST_DEVICE) before running.
#
#   ./scripts/migrate-ksu.sh export              read-only on the source, writes the export dir on the host
#   ./scripts/migrate-ksu.sh resolve             builds one verified zip per module on the host
#   ./scripts/migrate-ksu.sh install <batch>     installs a batch on the target, then reboots and checks
#   ./scripts/migrate-ksu.sh restore [lspd]      stages settings, applied by a one-shot post-fs-data script;
#                                                lspd (LSPosed scopes) waits until the module apps are installed
#   ./scripts/migrate-ksu.sh profiles            superuser grants, app profiles, templates, feature toggles
#   ./scripts/migrate-ksu.sh apps                installs the LSPosed module apps from source APKs
#   ./scripts/migrate-ksu.sh appdata             copies shared_prefs and databases for appdata.list
#   ./scripts/migrate-ksu.sh verify [lspd]       compares the target against the export
#
# Phases that write to the target only print what they would do unless --apply is given.
# Nothing is ever written to the source device. No fastboot, no flashing.
set -euo pipefail

SRC=${SRC_SERIAL:-}
DST=${DST_SERIAL:-}
SRC_DEVICE=${SRC_DEVICE:-mustang}
DST_DEVICE=${DST_DEVICE:-kodiak}

ROOT=$(cd "$(dirname "$0")" && pwd)
CFG_DIR=${MIGRATE_CONFIG_DIR:-$ROOT/migrate-config}
EXP=${EXPORT_DIR:-$ROOT/export-$(date +%F)}
MAP=$CFG_DIR/modules.map
SETTINGS=$CFG_DIR/settings.list
DST_TMP=/data/local/tmp/ksu-migrate
DST_STAGE=/data/adb/ksu-migrate

APPLY=0
ARGS=()
for a in "$@"; do
  case $a in
    --apply) APPLY=1 ;;
    *) ARGS+=("$a") ;;
  esac
done
set -- "${ARGS[@]}"

log() { printf '[%s] %s\n' "$(date +%T)" "$*" >&2; }
die() { log "ERROR: $*"; exit 1; }

# adb shell reads stdin, which would swallow the rest of any `while read` loop it runs in.
adb() { command adb "$@" < /dev/null; }

# Root shell script on a device, read from stdin so quoting stays local.
root_sh() {
  local serial=$1; shift
  printf '%s\n' "$*" | command adb -s "$serial" shell 'su -c sh'
}

doit() {
  if (( APPLY )); then "$@"; else log "dry-run: $*"; fi
}

check_devices() {
  [[ -n $SRC && -n $DST ]] || die "set SRC_SERIAL and DST_SERIAL environment variables"
  local d
  d=$(adb -s "$SRC" shell getprop ro.product.device 2>/dev/null | tr -d '\r') || true
  [[ $d == "$SRC_DEVICE" ]] || die "source $SRC is '$d', expected $SRC_DEVICE"
  d=$(adb -s "$DST" shell getprop ro.product.device 2>/dev/null | tr -d '\r') || true
  [[ $d == "$DST_DEVICE" ]] || die "target $DST is '$d', expected $DST_DEVICE"
}

map_rows() {
  rg -v '^\s*(#|$)' "$MAP"
}

src_field() {
  jq -r --arg id "$1" --arg f "$2" '.[] | select(.id == $id) | .[$f] // empty' "$EXP/modules.json"
}

zip_prop() {
  zip_read "$1" module.prop | tr -d '\r' | sed -n "s/^$2=//p" | head -1
}

# unzip cannot read xz entries (method 95, used by LSPosed), so read those raw and decode with lzma.
zip_read() {
  python3 - "$1" "$2" <<'PY' 2>/dev/null
import lzma, struct, sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
i = z.getinfo(sys.argv[2])
if i.compress_type != 95:
    sys.stdout.buffer.write(z.read(i)); sys.exit()
with open(sys.argv[1], "rb") as f:
    f.seek(i.header_offset)
    h = f.read(30)
    n, m = struct.unpack("<HH", h[26:30])
    f.seek(i.header_offset + 30 + n + m)
    sys.stdout.buffer.write(lzma.decompress(f.read(i.compress_size), format=lzma.FORMAT_XZ))
PY
}

# ---------------------------------------------------------------- export

cmd_export() {
  mkdir -p "$EXP"/{zips,profiles,templates,repack,settings}
  log "export to $EXP (Pixel 10 read-only)"

  root_sh "$SRC" 'ksud module list' > "$EXP/modules.json"
  jq -e 'length > 0' "$EXP/modules.json" > /dev/null || die "empty module list"
  root_sh "$SRC" 'cd /data/adb/modules && for m in *; do [ -d "$m" ] && [ -e "$m/skip_mount" ] && echo "$m"; done; true' \
    | tr -d '\r' > "$EXP/skip_mount.txt"
  root_sh "$SRC" 'ksud feature list' | tr -d '\r' > "$EXP/features.txt"

  root_sh "$SRC" 'ls /data/adb/ksu/profile/templates 2>/dev/null; true' | tr -d '\r' > "$EXP/templates.txt"
  while read -r t; do
    [[ -n $t ]] || continue
    root_sh "$SRC" "ksud profile get-template '$t'" > "$EXP/templates/$t.json"
  done < "$EXP/templates.txt"

  root_sh "$SRC" 'strings /data/adb/ksu/.allowlist' | tr -d '\r' \
    | rg -x '[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z0-9_]+)+' | sort -u > "$EXP/packages.txt"
  while read -r p; do
    if root_sh "$SRC" "ksud profile get '$p'" > "$EXP/profiles/$p.json.tmp" \
       && jq -e --arg p "$p" '.key == $p' "$EXP/profiles/$p.json.tmp" > /dev/null; then
      mv "$EXP/profiles/$p.json.tmp" "$EXP/profiles/$p.json"
    else
      rm -f "$EXP/profiles/$p.json.tmp"
    fi
  done < "$EXP/packages.txt"

  local batch id src ref
  while IFS='|' read -r batch id src ref; do
    case $src in
      local)
        adb -s "$SRC" pull "/sdcard/Download/$ref" "$EXP/zips/$id.local.zip" > /dev/null ;;
      repack)
        pull_module_tree "$id" "$ref" ;;
    esac
  done < <(map_rows)

  local paths
  paths=$(rg -v '^\s*(#|$)' "$SETTINGS" | tr '\n' ' ')
  root_sh "$SRC" "cd /data/adb && for p in $paths lspd/config/modules_config.db-wal lspd/config/modules_config.db-shm; do [ -f \"\$p\" ] && echo \"\$p\"; done; true" \
    | tr -d '\r' > "$EXP/settings/files.txt"
  adb -s "$SRC" exec-out "su -c 'cd /data/adb && tar -cf - $(tr '\n' ' ' < "$EXP/settings/files.txt")'" > "$EXP/settings/raw.tar"
  build_settings_tar

  local file keys
  while IFS='|' read -r id file keys; do
    mkdir -p "$EXP/module-props/$id"
    root_sh "$SRC" "cat /data/adb/modules/$id/$file" | tr -d '\r' > "$EXP/module-props/$id/$file"
  done < <(rg -v '^\s*(#|$)' "$CFG_DIR/module-props.map")

  sha256sum "$EXP"/zips/*.zip > "$EXP/zips.sha256" 2>/dev/null || true
  log "modules: $(jq length "$EXP/modules.json"), profiles: $(ls "$EXP/profiles" | wc -l), templates: $(wc -l < "$EXP/templates.txt"), settings files: $(wc -l < "$EXP/settings/files.txt")"
}

pull_module_tree() {
  local id=$1 excludes=$2 ex="" e
  for e in $excludes; do ex+=" --exclude=$id/$e"; done
  adb -s "$SRC" exec-out "su -c 'tar -cf - -C /data/adb/modules$ex $id'" > "$EXP/repack/$id.tar"
  [[ -s $EXP/repack/$id.tar ]] || die "empty module tree for $id"
}

build_settings_tar() {
  local tree=$EXP/settings/tree
  rm -rf "$tree"; mkdir -p "$tree"
  tar -xpf "$EXP/settings/raw.tar" -C "$tree"
  local db=$tree/lspd/config/modules_config.db
  if [[ -f $db ]]; then
    python3 - "$db" <<'PY'
import sqlite3, sys
c = sqlite3.connect(sys.argv[1])
c.execute("PRAGMA wal_checkpoint(TRUNCATE)")
ok = c.execute("PRAGMA integrity_check").fetchone()[0]
c.close()
if ok != "ok":
    sys.exit(f"modules_config.db integrity: {ok}")
PY
    rm -f "$db-wal" "$db-shm"
  fi
  # LSPosed drops modules whose app is not installed, so its db is a separate set (restore lspd).
  # File entries only: a directory entry would chmod /data/adb (0700) or a module dir on extract.
  local set filter
  for set in settings lspd; do
    [[ $set == lspd ]] && filter='^lspd/' || filter='^(?!lspd/)'
    (cd "$tree" && find . -type f -printf '%P\n' | sort | rg -P "$filter" > "$EXP/settings/$set.files" || true)
    (cd "$tree" && tar --owner=0 --group=0 --numeric-owner --no-recursion -cf "$EXP/settings/$set.tar" -T "$EXP/settings/$set.files")
    (cd "$tree" && tr '\n' '\0' < "$EXP/settings/$set.files" | xargs -0 -r sha256sum) > "$EXP/settings/$set.sha256"
  done
}

lspd_module_pkgs() {
  python3 - "$EXP/settings/tree/lspd/config/modules_config.db" <<'PY'
import sqlite3, sys
c = sqlite3.connect(sys.argv[1])
print("\n".join(r[0] for r in c.execute("select module_pkg_name from modules order by 1") if r[0] != "lspd"))
PY
}

lspd_missing_apps() {
  local pkgs
  pkgs=$(adb -s "$DST" shell pm list packages | tr -d '\r' | sed 's/^package://')
  lspd_module_pkgs | while read -r p; do echo "$pkgs" | rg -qx "$p" || echo "$p"; done
}

pkg_vc() {
  adb -s "$1" shell pm list packages --show-versioncode "$2" | tr -d '\r' \
    | sed -n "s/^package:$2 versionCode:\([0-9]*\)\$/\1/p"
}

# Checkpoint every SQLite file under a directory and drop its -wal/-shm/-journal files.
checkpoint_dbs() {
  python3 - "$1" <<'PY'
import os, sqlite3, sys
for root, _, files in os.walk(sys.argv[1]):
    for f in files:
        p = os.path.join(root, f)
        if f.endswith(("-wal", "-shm", "-journal")):
            continue
        with open(p, "rb") as h:
            if h.read(16) != b"SQLite format 3\x00":
                continue
        c = sqlite3.connect(p)
        c.execute("PRAGMA wal_checkpoint(TRUNCATE)")
        ok = c.execute("PRAGMA integrity_check").fetchone()[0]
        c.close()
        if ok != "ok":
            sys.exit(f"{p}: integrity {ok}")
        for s in ("-wal", "-shm", "-journal"):
            if os.path.exists(p + s):
                os.remove(p + s)
PY
}

# ---------------------------------------------------------------- resolve

cmd_resolve() {
  [[ -f $EXP/modules.json ]] || die "run export first"
  mkdir -p "$EXP/final"
  : > "$EXP/resolved.tsv"
  local batch id src ref want got how
  while IFS='|' read -r batch id src ref; do
    if [[ $src == exclude ]]; then
      printf '%s\t%s\texclude\t-\t%s\n' "$batch" "$id" "$ref" >> "$EXP/resolved.tsv"
      continue
    fi
    want=$(src_field "$id" versionCode)
    [[ -n $want ]] || die "$id is not installed on the Pixel 10"
    how=""
    if [[ $src == local ]] && check_zip "$EXP/zips/$id.local.zip" "$id" "$want"; then
      cp "$EXP/zips/$id.local.zip" "$EXP/final/$id.zip"; how="local:$ref"
    fi
    if [[ -z $how && $src != repack ]] && fetch_update_zip "$id" && check_zip "$EXP/zips/$id.url.zip" "$id" "$want"; then
      cp "$EXP/zips/$id.url.zip" "$EXP/final/$id.zip"; how="url"
    fi
    if [[ -z $how ]]; then
      [[ -s $EXP/repack/$id.tar ]] || pull_module_tree "$id" "$([[ $src == repack ]] && echo "$ref")"
      build_repack "$id"
      check_zip "$EXP/final/$id.zip" "$id" "$want" || die "repacked $id does not match versionCode $want"
      how="repack"
    fi
    got=$(sha256sum "$EXP/final/$id.zip" | cut -d' ' -f1)
    printf '%s\t%s\t%s\t%s\t%s\n' "$batch" "$id" "$how" "$want" "$got" >> "$EXP/resolved.tsv"
    log "$id: $how (versionCode $want)"
  done < <(map_rows)
  column -t -s $'\t' "$EXP/resolved.tsv"
}

check_zip() {
  local zip=$1 id=$2 want=$3
  [[ -s $zip ]] || return 1
  local zid zvc
  zid=$(zip_prop "$zip" id); zvc=$(zip_prop "$zip" versionCode)
  if [[ $zid == "$id" && $zvc == "$want" ]]; then return 0; fi
  log "$id: $(basename "$zip") has id=$zid versionCode=$zvc, want $want"
  return 1
}

fetch_update_zip() {
  local id=$1 uj url
  uj=$(src_field "$id" updateJson)
  [[ -n $uj ]] || return 1
  url=$(curl -fsSL --max-time 30 "$uj" | jq -r '.zipUrl // empty') || return 1
  [[ -n $url ]] || return 1
  curl -fsSL --max-time 300 -o "$EXP/zips/$id.url.zip" "$url" || return 1
  echo "$url" > "$EXP/zips/$id.url.txt"
}

build_repack() {
  local id=$1 dir=$EXP/repack/$id.d
  rm -rf "$dir"; mkdir -p "$dir"
  tar -xpf "$EXP/repack/$id.tar" -C "$dir"
  local mod=$dir/$id
  [[ -f $mod/module.prop ]] || die "$id tree has no module.prop"
  rm -f "$mod"/{disable,remove,update} "$mod"/module.prop.bak

  {
    echo '# Generated by ksu-migrate: restore the file modes of the Pixel 10 install.'
    (cd "$mod" && find . -mindepth 1 -type d -printf '%P %m\n') | sort | while read -r p m; do
      [[ $m == 755 ]] || echo "set_perm \"\$MODPATH/$p\" 0 0 0$m"
    done
    (cd "$mod" && find . -type f -printf '%P %m\n') | sort | while read -r p m; do
      [[ $m == 644 || $p == customize.sh ]] || echo "set_perm \"\$MODPATH/$p\" 0 0 0$m"
    done
  } > "$mod/customize.sh"

  mkdir -p "$mod/META-INF/com/google/android"
  cat > "$mod/META-INF/com/google/android/update-binary" <<'EOF'
#!/sbin/sh
umask 022
OUTFD=$2
ZIPFILE=$3
ui_print() { echo "$1"; }
mount /data 2>/dev/null
[ -f /data/adb/magisk/util_functions.sh ] || { ui_print "Install from the root manager"; exit 1; }
. /data/adb/magisk/util_functions.sh
install_module
exit 0
EOF
  echo '#MAGISK' > "$mod/META-INF/com/google/android/updater-script"
  rm -f "$EXP/final/$id.zip"
  (cd "$mod" && zip -qr -X "$EXP/final/$id.zip" .)
}

# ---------------------------------------------------------------- install

wait_boot() {
  log "waiting for the Pixel 11 to boot"
  timeout 600 adb -s "$DST" wait-for-device
  local i
  for i in $(seq 1 120); do
    [[ $(adb -s "$DST" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r') == 1 ]] && break
    sleep 5
  done
  [[ $(adb -s "$DST" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r') == 1 ]] || die "Pixel 11 did not finish booting"
  sleep 20
}

health() {
  log "health check"
  adb -s "$DST" shell 'echo "uname: $(uname -r)"; echo "slot: $(getprop ro.boot.slot_suffix)"; echo "boot_completed: $(getprop sys.boot_completed)"; cmd wifi status 2>/dev/null | head -2'
  root_sh "$DST" 'id' | tr -d '\r'
  root_sh "$DST" 'ksud module list' | jq -r '.[] | "  \(.id) \(.version) enabled=\(.enabled)"' || log "ksud module list failed"
}

send_key() {
  local code
  case $1 in
    VOLUMEUP) code=115 ;;
    VOLUMEDOWN) code=114 ;;
    *) die "unknown key $1" ;;
  esac
  # getevent is restarted every second by the prompt loops, so press a few times.
  root_sh "$DST" "dev=\$(getevent -pl 2>/dev/null | awk '/add device/ {d=\$4} /KEY_VOLUMEDOWN/ {print d; exit}')
    [ -n \"\$dev\" ] || exit 1
    for i in 1 2 3; do
      sendevent \$dev 1 $code 1; sendevent \$dev 0 0 0; sendevent \$dev 1 $code 0; sendevent \$dev 0 0 0
      sleep 1.3
    done" > /dev/null
}

install_one() {
  local id=$1 line aid re key
  set +e
  root_sh "$DST" "ksud module install $DST_TMP/$id.zip 2>&1; echo \"KSU_MIGRATE_RC=\$?\"" | tr -d '\r' \
    | while IFS= read -r line; do
        printf '    %s\n' "$line" >&2
        [[ $line == KSU_MIGRATE_RC=* ]] && echo "${line#KSU_MIGRATE_RC=}"
        while IFS='|' read -r aid re key; do
          if [[ $aid == "$id" && $line =~ $re ]]; then
            log "answering '$re' with $key"
            send_key "$key" &
          fi
        done < <(rg -v '^\s*(#|$)' "$CFG_DIR/answers.map")
      done > "$EXP/.rc"
  wait
  set -e
  [[ $(cat "$EXP/.rc") == 0 ]] || die "ksud module install $id failed (rc $(cat "$EXP/.rc"))"
}

sync_module_props() {
  local id=$1 aid file keys k v
  while IFS='|' read -r aid file keys; do
    [[ $aid == "$id" ]] || continue
    local srcf=$EXP/module-props/$id/$file
    [[ -s $srcf ]] || die "missing $srcf, run export"
    for k in $keys; do
      v=$(sed -n "s/^$k=//p" "$srcf" | head -1)
      [[ -n $v ]] || continue
      log "$id $file: $k=$v"
      doit root_sh "$DST" "f=/data/adb/modules_update/$id/$file; [ -f \$f ] || f=/data/adb/modules/$id/$file
        if grep -q '^$k=' \$f; then sed -i 's|^$k=.*|$k=$v|' \$f; else echo '$k=$v' >> \$f; fi"
    done
  done < <(rg -v '^\s*(#|$)' "$CFG_DIR/module-props.map")
}

cmd_install() {
  local want=${1:?batch number}
  [[ -s $EXP/resolved.tsv ]] || die "run resolve first"
  local batch id how vc sha n=0 have
  have=$(root_sh "$DST" 'ksud module list' | jq -r '.[] | "\(.id) \(.versionCode)"')
  while IFS=$'\t' read -r batch id how vc sha; do
    [[ $batch == "$want" ]] || continue
    n=$((n + 1))
    if [[ ${FORCE:-0} != 1 ]] && rg -qx "$id $vc" <<< "$have"; then
      log "skip $id: versionCode $vc already installed"
      continue
    fi
    local zip=$EXP/final/$id.zip
    [[ $(sha256sum "$zip" | cut -d' ' -f1) == "$sha" ]] || die "$id zip changed since resolve"
    log "install $id ($how)"
    doit adb -s "$DST" shell "mkdir -p $DST_TMP"
    doit adb -s "$DST" push "$zip" "$DST_TMP/$id.zip"
    if (( APPLY )); then install_one "$id"; else log "dry-run: ksud module install $DST_TMP/$id.zip"; fi
    sync_module_props "$id"
    if rg -qx "$id" "$EXP/skip_mount.txt"; then
      doit root_sh "$DST" "[ -d /data/adb/modules_update/$id ] && touch /data/adb/modules_update/$id/skip_mount || touch /data/adb/modules/$id/skip_mount"
    fi
    if [[ $(src_field "$id" enabled) == false ]]; then
      doit root_sh "$DST" "ksud module disable $id"
    fi
  done < "$EXP/resolved.tsv"
  (( n > 0 )) || die "batch $want has no modules"
  doit root_sh "$DST" "rm -rf $DST_TMP"
  if (( APPLY )); then
    adb -s "$DST" reboot
    sleep 10
    wait_boot
    health
  fi
}

# ---------------------------------------------------------------- restore

# restore          module settings
# restore lspd     LSPosed scopes; refused while module apps are missing (FORCE=1 overrides)
cmd_restore() {
  local set=${1:-settings}
  [[ $set == settings || $set == lspd ]] || die "restore takes no argument or 'lspd'"
  [[ -s $EXP/settings/$set.tar ]] || die "run export first"
  if [[ $set == lspd ]]; then
    local missing
    missing=$(lspd_missing_apps)
    if [[ -n $missing && ${FORCE:-0} != 1 ]]; then
      die "LSPosed module apps missing on the Pixel 11 (LSPosed would drop them): $(echo $missing)"
    fi
  fi
  local paths backup
  paths=$(tr '\n' ' ' < "$EXP/settings/$set.files")
  backup=$paths
  [[ $set == lspd ]] && backup+=" lspd/config/modules_config.db-wal lspd/config/modules_config.db-shm"
  log "backing up the Pixel 11 copies of: $backup"
  if (( APPLY )); then
    adb -s "$DST" exec-out "su -c 'cd /data/adb && tar -cf - \$(for p in $backup; do [ -e \$p ] && echo \$p; done) 2>/dev/null'" \
      > "$EXP/settings/pixel11-before-$set.tar" || true
  fi
  local hook=/data/adb/post-fs-data.d/zz-ksu-migrate-restore.sh
  local tmp
  tmp=$(mktemp)
  cat > "$tmp" <<EOF
#!/system/bin/sh
S=$DST_STAGE
[ -f \$S/$set.tar ] || { rm -f "\$0"; exit 0; }
rm -f /data/adb/lspd/config/modules_config.db-wal /data/adb/lspd/config/modules_config.db-shm
tar -xpf \$S/$set.tar -C /data/adb > \$S/restore-$set.log 2>&1
echo "exit \$?" >> \$S/restore-$set.log
mv \$S/$set.tar \$S/$set.tar.applied
rm -f "\$0"
EOF
  doit adb -s "$DST" push "$EXP/settings/$set.tar" "/data/local/tmp/ksu-migrate-$set.tar"
  doit adb -s "$DST" push "$tmp" "/data/local/tmp/ksu-migrate-restore.sh"
  doit root_sh "$DST" "mkdir -p $DST_STAGE /data/adb/post-fs-data.d && chmod 0700 $DST_STAGE && mv /data/local/tmp/ksu-migrate-$set.tar $DST_STAGE/$set.tar && mv /data/local/tmp/ksu-migrate-restore.sh $hook && chmod 0755 $hook && chown 0:0 $hook $DST_STAGE/$set.tar"
  rm -f "$tmp"
  if (( APPLY )); then
    adb -s "$DST" reboot
    sleep 10
    wait_boot
    root_sh "$DST" "cat $DST_STAGE/restore-$set.log; ls $hook 2>&1; cd /data/adb && sha256sum $paths" | tr -d '\r' > "$EXP/settings/pixel11-after-$set.txt"
    cat "$EXP/settings/pixel11-after-$set.txt"
    local bad=0 h p
    while read -r h p; do
      rg -qF "$h  $p" "$EXP/settings/pixel11-after-$set.txt" || { log "mismatch: $p"; bad=1; }
    done < "$EXP/settings/$set.sha256"
    (( bad == 0 )) && log "all $set files match the Pixel 10 export"
    if [[ $set == lspd ]]; then
      # system_server modules load before lspd refreshes the Pixel 10 APK paths from the
      # package manager, so they only load from the second boot on.
      log "second reboot so system_server modules load with the refreshed APK paths"
      adb -s "$DST" reboot
      sleep 10
      wait_boot
      root_sh "$DST" 'cat /data/adb/lspd/log/verbose_*.log' | rg -q 'Failed to open APK' \
        && log "WARNING: lspd still reports missing module APKs" || log "no missing module APKs this boot"
    fi
    health
  fi
}

# ---------------------------------------------------------------- profiles

cmd_profiles() {
  [[ -d $EXP/profiles ]] || die "run export first"
  : > "$EXP/profiles.report"
  local f pkg uid
  for f in "$EXP"/profiles/*.json; do
    pkg=$(jq -r .key "$f")
    uid=$(adb -s "$DST" shell pm list packages -U "$pkg" | tr -d '\r' \
          | sed -n "s/^package:$pkg uid:\([0-9,]*\)\$/\1/p" | cut -d, -f1)
    if [[ -z $uid ]]; then
      echo "skip $pkg (not installed on the Pixel 11)" | tee -a "$EXP/profiles.report" >&2
      continue
    fi
    jq --argjson uid "$uid" '.uid = $uid' "$f" > "$EXP/profiles/.$pkg.dst"
    echo "set $pkg uid $(jq .uid "$f") -> $uid" | tee -a "$EXP/profiles.report" >&2
    doit adb -s "$DST" push "$EXP/profiles/.$pkg.dst" "/data/local/tmp/ksu-migrate-profile.json"
    doit root_sh "$DST" "ksud profile set /data/local/tmp/ksu-migrate-profile.json && rm -f /data/local/tmp/ksu-migrate-profile.json"
  done

  local t
  while read -r t; do
    [[ -n $t && -s $EXP/templates/$t.json ]] || continue
    echo "template $t" | tee -a "$EXP/profiles.report" >&2
    doit adb -s "$DST" push "$EXP/templates/$t.json" "/data/local/tmp/ksu-migrate-template"
    doit root_sh "$DST" "ksud profile set-template '$t' \"\$(cat /data/local/tmp/ksu-migrate-template)\" && rm -f /data/local/tmp/ksu-migrate-template"
  done < "$EXP/templates.txt"

  local name val cur
  root_sh "$DST" 'ksud feature list' | tr -d '\r' > "$EXP/features.pixel11-before.txt"
  while read -r name val; do
    cur=$(feature_values < "$EXP/features.pixel11-before.txt" | awk -v n="$name" '$1 == n {print $2}')
    [[ -n $cur ]] || { echo "feature $name not on the Pixel 11" | tee -a "$EXP/profiles.report" >&2; continue; }
    [[ $cur == "$val" ]] && continue
    echo "feature $name $cur -> $val" | tee -a "$EXP/profiles.report" >&2
    # selinux_hide returns EAGAIN until it boots with the feature saved on; the save below handles that.
    doit root_sh "$DST" "ksud feature set $name $val" \
      || echo "feature $name: set failed, takes effect after save and reboot" | tee -a "$EXP/profiles.report" >&2
  done < <(feature_values < "$EXP/features.txt")
  doit root_sh "$DST" 'ksud feature save'
}

feature_values() {
  sed -nE 's/^\[(ENABLED|DISABLED)[^]]*\] ([a-z_]+) \(ID=.*/\2 \1/p' | sed 's/ ENABLED$/ 1/; s/ DISABLED$/ 0/'
}

# ---------------------------------------------------------------- verify

cmd_verify() {
  root_sh "$DST" 'ksud module list' > "$EXP/modules.pixel11.json"
  local report=$EXP/verify.txt
  {
    echo "== modules (Pixel 10 -> Pixel 11)"
    jq -r --slurpfile dst "$EXP/modules.pixel11.json" '
      .[] | . as $s | ($dst[0][] | select(.id == $s.id)) as $d
      | "\($s.id): \($s.versionCode) -> \($d.versionCode // "MISSING"), enabled \($s.enabled) -> \($d.enabled // "-")"' \
      "$EXP/modules.json"
    jq -r --slurpfile dst "$EXP/modules.pixel11.json" '
      .[] | .id as $id | select([$dst[0][].id] | index($id) | not) | "\($id): not on the Pixel 11"' "$EXP/modules.json"
    echo "== skip_mount"
    while read -r id; do
      [[ -n $id ]] || continue
      echo "$id: $(root_sh "$DST" "[ -e /data/adb/modules/$id/skip_mount ] && echo yes || echo no" | tr -d '\r')"
    done < "$EXP/skip_mount.txt"
    echo "== profiles"
    local f pkg
    for f in "$EXP"/profiles/*.json; do
      pkg=$(jq -r .key "$f")
      echo "$pkg: $(root_sh "$DST" "ksud profile get $pkg" 2>/dev/null | jq -c '{uid, allow_su, domain: .root.selinux_domain}' 2>/dev/null || echo none)"
    done
    echo "== features"
    feature_values < <(root_sh "$DST" 'ksud feature list' | tr -d '\r')
    echo "== device"
    adb -s "$DST" shell 'uname -r; getprop ro.boot.slot_suffix; getprop sys.boot_completed; cmd wifi status 2>/dev/null | head -1'
  } | tr -d '\r' | tee "$report"
}

# ---------------------------------------------------------------- LSPosed apps

cmd_apps() {
  [[ -f $EXP/settings/tree/lspd/config/modules_config.db ]] || die "run export first"
  mkdir -p "$EXP/apks"
  : > "$EXP/apks.tsv"
  local pkg svc dvc p d f
  while read -r pkg; do
    svc=$(pkg_vc "$SRC" "$pkg")
    [[ -n $svc ]] || { log "skip $pkg: not installed on the Pixel 10"; continue; }
    dvc=$(pkg_vc "$DST" "$pkg")
    if [[ -n $dvc ]] && (( dvc >= svc )); then
      log "skip $pkg: Pixel 11 has versionCode $dvc (Pixel 10 $svc)"
      printf '%s\t%s\tpresent\t%s\n' "$pkg" "$svc" "$dvc" >> "$EXP/apks.tsv"
      continue
    fi
    d=$EXP/apks/$pkg
    rm -rf "$d"; mkdir -p "$d"
    while read -r p; do
      adb -s "$SRC" pull "$p" "$d/" > /dev/null
    done < <(adb -s "$SRC" shell pm path "$pkg" | tr -d '\r' | sed -n 's/^package://p')
    local apks=("$d"/*.apk)
    [[ -s ${apks[0]} ]] || die "no APK pulled for $pkg"
    (cd "$d" && sha256sum ./*.apk) > "$d/sha256"
    log "install $pkg versionCode $svc (${#apks[@]} apk)"
    if (( ${#apks[@]} > 1 )); then
      doit adb -s "$DST" install-multiple -r "${apks[@]}"
    else
      doit adb -s "$DST" install -r "${apks[0]}"
    fi
    if (( APPLY )); then
      dvc=$(pkg_vc "$DST" "$pkg")
      [[ $dvc == "$svc" ]] || die "$pkg on the Pixel 11 is versionCode '$dvc', want $svc"
    fi
    for f in "${apks[@]}"; do
      printf '%s\t%s\t%s\t%s  %s\n' "$pkg" "$svc" "$( ((APPLY)) && echo installed || echo planned)" \
        "$(sha256sum "$f" | cut -d' ' -f1)" "$(basename "$f")" >> "$EXP/apks.tsv"
    done
  done < <(lspd_module_pkgs)
  column -t -s $'\t' "$EXP/apks.tsv"
}

# App settings for module apps listed in appdata.list: shared_prefs and databases from the
# credential-encrypted and device-encrypted data dirs. Caches, files/, no_backup/ stay behind.
cmd_appdata() {
  local list=$CFG_DIR/appdata.list pkg area base dir
  mkdir -p "$EXP/appdata"
  while read -r pkg; do
    local out=$EXP/appdata/$pkg
    rm -rf "$out"; mkdir -p "$out"
    for area in ce de; do
      [[ $area == ce ]] && base=/data/data/$pkg || base=/data/user_de/0/$pkg
      mkdir -p "$out/$area"
      root_sh "$SRC" "cd $base 2>/dev/null || exit 0; for d in shared_prefs databases; do [ -d \$d ] && echo \"\$d \$(stat -c %a \$d)\"; done; true" \
        | tr -d '\r' > "$out/$area.dirs"
      [[ -s $out/$area.dirs ]] || continue
      adb -s "$SRC" exec-out "su -c 'cd $base && tar -cf - $(cut -d' ' -f1 "$out/$area.dirs" | tr '\n' ' ')'" \
        | tar -xf - -C "$out/$area"
      checkpoint_dbs "$out/$area"
      (cd "$out/$area" && find . -type f -printf '%P\n' | sort > "../$area.files")
      (cd "$out/$area" && tar --owner=0 --group=0 --numeric-owner --no-recursion -cf "../$area.tar" -T "../$area.files")
      (cd "$out/$area" && tr '\n' '\0' < "../$area.files" | xargs -0 -r sha256sum) > "$out/$area.sha256"
    done
    log "$pkg: $(cat "$out"/ce.files "$out"/de.files 2>/dev/null | wc -l) files exported"
  done < <(rg -v '^\s*(#|$)' "$list")

  (( APPLY )) || { log "dry-run: export done, restore needs --apply"; return 0; }

  local bad=0 h p
  while read -r pkg; do
    pkg_vc "$DST" "$pkg" | rg -q . || die "$pkg is not installed on the Pixel 11, run apps first"
  done < <(rg -v '^\s*(#|$)' "$list")
  while read -r pkg; do
    local out=$EXP/appdata/$pkg
    root_sh "$DST" "am force-stop $pkg"
    for area in ce de; do
      [[ -s $out/$area.files ]] || continue
      [[ $area == ce ]] && base=/data/data/$pkg || base=/data/user_de/0/$pkg
      [[ -e $out/pixel11-before-$area.tar ]] \
        || adb -s "$DST" exec-out "su -c 'cd $base && tar -cf - shared_prefs databases 2>/dev/null'" \
             > "$out/pixel11-before-$area.tar" || true
      adb -s "$DST" push "$out/$area.tar" "/data/local/tmp/ksu-migrate-appdata.tar" > /dev/null
      local mk=""
      while read -r dir mode; do mk+="mkdir -p $dir && chmod $mode $dir && "; done < "$out/$area.dirs"
      # restorecon labels from file_contexts only, which drops the per-app MLS categories;
      # installd gives every file the data dir's label, so copy that instead.
      local dirs
      dirs=$(cut -d' ' -f1 "$out/$area.dirs" | tr '\n' ' ')
      root_sh "$DST" "set -e; cd $base; owner=\$(stat -c %u:%g .); ctx=\$(stat -c %C .)
        ${mk}rm -f databases/*-wal databases/*-shm databases/*-journal
        tar -xpf /data/local/tmp/ksu-migrate-appdata.tar
        find $dirs -type f -exec touch {} +
        chown -R \$owner $dirs
        chcon -R \"\$ctx\" $dirs
        rm -f /data/local/tmp/ksu-migrate-appdata.tar"
      root_sh "$DST" "cd $base && sha256sum $(tr '\n' ' ' < "$out/$area.files")" | tr -d '\r' > "$out/pixel11-after-$area.sha256"
      while read -r h p; do
        rg -qF "$h  $p" "$out/pixel11-after-$area.sha256" || { log "$pkg $area mismatch: $p"; bad=1; }
      done < "$out/$area.sha256"
      local wrong
      wrong=$(root_sh "$DST" "cd $base && want=\$(stat -c '%u:%g %C' .); for f in $(tr '\n' ' ' < "$out/$area.files"); do [ \"\$(stat -c '%u:%g %C' \$f)\" = \"\$want\" ] || echo \$f; done" | tr -d '\r')
      [[ -z $wrong ]] || { log "$pkg $area owner/label differs from the data dir: $wrong"; bad=1; }
    done
    log "$pkg: restored"
  done < <(rg -v '^\s*(#|$)' "$list")
  (( bad == 0 )) && log "all app settings match the export, owner and label match each data dir"
  return "$bad"
}

cmd_verify_lspd() {
  local out=$EXP/lspd-verify
  rm -rf "$out"; mkdir -p "$out"
  adb -s "$DST" exec-out "su -c 'cd /data/adb/lspd/config && tar -cf - modules_config.db modules_config.db-wal modules_config.db-shm 2>/dev/null'" \
    | tar -xf - -C "$out"
  checkpoint_dbs "$out"
  adb -s "$DST" shell pm list packages | tr -d '\r' | sed 's/^package://' > "$out/pixel11-packages.txt"
  echo system >> "$out/pixel11-packages.txt"
  python3 - "$EXP/settings/tree/lspd/config/modules_config.db" "$out/modules_config.db" "$out/pixel11-packages.txt" <<'PY' | tee "$out/compare.txt"
import sqlite3, sys
installed = set(open(sys.argv[3]).read().split())
q = {
    "modules": "select module_pkg_name from modules",
    "scope": "select module_pkg_name, app_pkg_name, user_id from scope",
    "modules_state": "select module_pkg_name, user_id, enabled from modules_state",
    "module_configs": "select module_pkg_name, user_id, group_name, key_name, data from module_configs",
}
a, b = sqlite3.connect(sys.argv[1]), sqlite3.connect(sys.argv[2])
bad = 0
for name, sql in q.items():
    x, y = set(a.execute(sql)), set(b.execute(sql))
    print(f"{name}: Pixel 10 {len(x)}, Pixel 11 {len(y)}, missing {len(x - y)}, extra {len(y - x)}")
    for r in sorted(x - y, key=str):
        if name == "scope" and r[1] not in installed:
            print("  dropped", r[:3], "(app not installed on the Pixel 11)")
        else:
            print("  missing", r[:3]); bad = 1
    for r in sorted(y - x, key=str): print("  extra  ", r[:3])
print("apk paths:")
for m, p in b.execute("select module_pkg_name, apk_path from modules order by 1"):
    print(f"  {m}: {p}")
sys.exit(bad)
PY
}

# ---------------------------------------------------------------- main

[[ $# -ge 1 ]] || { sed -n '2,16p' "$0"; exit 1; }
check_devices
case $1 in
  export) cmd_export ;;
  resolve) cmd_resolve ;;
  install) cmd_install "${2:-}" ;;
  restore) cmd_restore "${2:-}" ;;
  profiles) cmd_profiles ;;
  apps) cmd_apps ;;
  appdata) cmd_appdata ;;
  verify) if [[ ${2:-} == lspd ]]; then cmd_verify_lspd; else cmd_verify; fi ;;
  *) die "unknown phase $1" ;;
esac
