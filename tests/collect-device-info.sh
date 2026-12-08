#!/usr/bin/env bash
# Collect non-destructive device evidence for a runtime verification report.
# Requires adb and an attached, authorised device with developer options on.
# This script does not root the device and does not change system settings.

set -o errexit
set -o nounset
set -o pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BROWSER_PACKAGE=${GRAPHITE_BROWSER_PACKAGE:-$(
    python3 - "$ROOT/config/upstream.json" <<'PY'
import json
import sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["project"]["browser_package"])
PY
)}
OUTDIR=${1:-"./device-report-$(date -u +%Y%m%dT%H%M%SZ)"}
USER_ID=${GRAPHITE_USER_ID:-$(adb shell am get-current-user | tr -d '\r')}

command -v adb >/dev/null || { echo "adb not found" >&2; exit 1; }
[[ $(adb get-state 2>/dev/null) == device ]] || { echo "no authorised device" >&2; exit 1; }
[[ $USER_ID =~ ^[0-9]+$ ]] || { echo "invalid Android user id: $USER_ID" >&2; exit 1; }

mkdir -p "$OUTDIR"

{
    echo "collected_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    for prop in ro.product.manufacturer ro.product.model ro.product.device \
                ro.build.fingerprint ro.build.version.release ro.build.version.sdk \
                ro.product.cpu.abilist ro.boot.verifiedbootstate ro.boot.flash.locked; do
        printf '%s=%s\n' "$prop" "$(adb shell getprop "$prop" | tr -d '\r')"
    done
} > "$OUTDIR/device.txt"

adb shell pm list packages --user "$USER_ID" | tr -d '\r' | sort > "$OUTDIR/packages.txt"
adb shell dumpsys package "$BROWSER_PACKAGE" > "$OUTDIR/browser-package.txt" 2>&1 || true
adb shell ps -A > "$OUTDIR/processes.txt" 2>&1 || true

{
    echo "# Runtime evidence"
    echo
    echo "Device: $(grep '^ro.product.model=' "$OUTDIR/device.txt" | cut -d= -f2-)"
    echo "Fingerprint: $(grep '^ro.build.fingerprint=' "$OUTDIR/device.txt" | cut -d= -f2-)"
    echo "SDK: $(grep '^ro.build.version.sdk=' "$OUTDIR/device.txt" | cut -d= -f2-)"
    echo
    echo "Browser installed: $(grep -c "^package:$BROWSER_PACKAGE$" "$OUTDIR/packages.txt" || true)"
    echo
    echo "## Package evidence"
    grep -E 'versionCode|versionName|signatures|requested permissions|android.permission' \
        "$OUTDIR/browser-package.txt" | head -80 || true
    echo
    echo "## Manual checks still required"
    echo
    echo "- [ ] renderer processes are isolated"
    echo "- [ ] strict site isolation is active"
    echo "- [ ] HTTPS-only mode is active"
    echo "- [ ] per-site JIT can be disabled and pages still work"
    echo "- [ ] content blocking works with the bundled filter lists"
    echo "- [ ] upgrade over the previous release preserves data"
    echo "- [ ] MTE status (if hardware capable) is recorded"
} > "$OUTDIR/REPORT.md"

echo "report written to $OUTDIR"
