#!/usr/bin/env bash
# Prepare an unsigned production build for transfer to the Linux signing host.
# This script reads only public build metadata and the unsigned APK.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

DEST=${1:-}
[[ -n $DEST ]] || die "usage: $0 <transfer-directory>"

BUILD_RESULT="$RESULTS_DIR/last-build.json"
[[ -f $BUILD_RESULT ]] || die "no completed build found"
APK="$OUT_DIR/apks/VanadiumBrowser.apk"
[[ -f $APK ]] || die "unsigned browser APK missing: $APK"

python3 - "$BUILD_RESULT" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as handle:
    state = json.load(handle)
if state.get("signing_pending") is not True:
    raise SystemExit("build result is not marked signing_pending")
if state.get("dev_key") is True:
    raise SystemExit("refusing to transfer a development-key build")
if state.get("cert_digest"):
    raise SystemExit("unsigned build unexpectedly has a certificate digest")
PY

mkdir -p "$DEST/out/apks" "$DEST/state"
cp "$APK" "$DEST/out/apks/VanadiumBrowser.apk"
cp "$BUILD_RESULT" "$DEST/state/last-build.json"
python3 - "$BUILD_RESULT" "$DEST/out/apks/VanadiumBrowser.apk" "$DEST/TRANSFER.json" <<'PY'
import hashlib, json, pathlib, sys
state = json.load(open(sys.argv[1], encoding="utf-8"))
apk = pathlib.Path(sys.argv[2])
data = {
    "version_name": state["version_name"],
    "browser_version_code": state["browser_version_code"],
    "source_key": state["source_key"],
    "browser_sha256": hashlib.sha256(apk.read_bytes()).hexdigest(),
    "browser_size": apk.stat().st_size,
    "signing_pending": True,
}
pathlib.Path(sys.argv[3]).write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
print(json.dumps(data, indent=2))
PY
(cd "$DEST" && sha256sum out/apks/VanadiumBrowser.apk state/last-build.json TRANSFER.json > SHA256SUMS)
info "transfer prepared: $DEST"
cat <<EOF

On the Linux signing host, from the Graphite repository:

  export GRAPHITE_SIGN_TRANSFER=1
  export GRAPHITE_OUT_DIR="$DEST/out"
  export GRAPHITE_RESULTS_DIR="$DEST/state"
  export GRAPHITE_DIST_DIR="<release-dist>"
  export GRAPHITE_KEYSTORE="<production-keystore>"
  export GRAPHITE_KEY_ALIAS="graphite-release"
  export GRAPHITE_KEY_PASS_FILE="<passfile>"
  scripts/sign-apks.sh

The Linux checkout must be at the same source commit and patch series.
EOF
