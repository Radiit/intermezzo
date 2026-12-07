#!/bin/bash
# Data check of the 1.1 -> 1.2 update, no UI driving: run 1.1, add a saved fact,
# install 1.2 over it, run it, and compare what is stored in the App Group.
# Usage: upgrade_data.sh <sim udid> <1.1 app> <1.2 app> <outdir>
set -u
SIM=$1; APP11=$2; APP12=$3; OUT=$4; B=it-is.intermezzo; SAVED=capacitor-dram-invention
mkdir -p "$OUT"; L="$OUT/steps.log"
log() { printf '%-15s %s %s\n' upgrade-data "$1" "$2" | tee -a "$L"; }
grp() {  # unsigned builds have no App Group, so the suite lands in the app's own container
  local g; g=$(xcrun simctl get_app_container "$SIM" "$B" groups 2>/dev/null | awk '/group.app.intermezzo/ {print $2}')
  [ -n "$g" ] && [ -d "$g/Library/Preferences" ] && ls "$g/Library/Preferences" | grep -q group.app.intermezzo && { echo "$g"; return; }
  xcrun simctl get_app_container "$SIM" "$B" data
}
dump() {  # $1 = label
  local P; P="$(grp)/Library/Preferences/group.app.intermezzo.plist"
  cp "$P" "$OUT/$1.plist" 2>/dev/null || { log FAIL "$1: no App Group prefs at $P"; find "$(xcrun simctl get_app_container "$SIM" "$B" data)" -name "*.plist" | tee -a "$L"; return; }
  plutil -extract collection.v1 raw -o - "$P" 2>/dev/null | base64 -D > "$OUT/$1-collection.json" || true
  plutil -extract intermezzo.saved_fact_ids json -o "$OUT/$1-saved.json" "$P" 2>/dev/null || echo '[]' > "$OUT/$1-saved.json"
  log INFO "$1 collection: $(cat "$OUT/$1-collection.json")"
  log INFO "$1 saved: $(cat "$OUT/$1-saved.json")"
}
run_app() { xcrun simctl launch "$SIM" "$B" >/dev/null; sleep "$1"; xcrun simctl terminate "$SIM" "$B" || true; sleep 4; }

xcrun simctl install "$SIM" "$APP11"
run_app 20
P="$(grp)/Library/Preferences/group.app.intermezzo"
xcrun simctl spawn "$SIM" defaults write "$P" intermezzo.saved_fact_ids -array "$SAVED"
sleep 2
dump before
xcrun simctl screenshot "$SIM" "$OUT/before.png" >/dev/null 2>&1 || true

xcrun simctl install "$SIM" "$APP12"
xcrun simctl launch "$SIM" "$B" >/dev/null; sleep 20
xcrun simctl io "$SIM" screenshot "$OUT/after-launch.png" >/dev/null 2>&1 || true
alive=$(xcrun simctl spawn "$SIM" launchctl list | grep -c "$B" || true)
[ "$alive" -gt 0 ] && log PASS "1.2 is running after the update" || log FAIL "1.2 is not running after the update"
xcrun simctl terminate "$SIM" "$B" || true; sleep 4
dump after

python3 - "$OUT" <<'PY' | tee -a "$L"
import json, sys
out = sys.argv[1]
def load(name, default):
    try: return json.load(open(f"{out}/{name}"))
    except Exception: return default
b, a = load("before-collection.json", {}), load("after-collection.json", {})
bs, as_ = set(load("before-saved.json", [])), set(load("after-saved.json", []))
def line(ok, what): print(f"{'upgrade-data':15} {'PASS' if ok else 'FAIL'} {what}")
line(bool(b.get("ids")), f"1.1 stored a collection ({len(b.get('ids', []))} facts)")
line(set(b.get("ids", [])) <= set(a.get("ids", [])), f"1.2 kept every collected fact ({len(a.get('ids', []))} now)")
line(a.get("firstDay") == b.get("firstDay"), f"first day kept ({a.get('firstDay')})")
line("capacitor-dram-invention" in bs and bs <= as_, f"saved facts kept ({sorted(as_)})")
PY
