#!/usr/bin/env bash
# Create a local development signing key. This key is ONLY for development
# builds and must never sign a published release.
#
# Production keys are created offline following docs/MAINTAINING.md.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

KEYSTORE=${GRAPHITE_DEV_KEYSTORE:-"$ROOT/keys/dev.keystore"}
PASSFILE="$ROOT/keys/dev.pass"
ALIAS=${GRAPHITE_DEV_KEY_ALIAS:-graphite-dev}

need openssl
mkdir -p "$ROOT/keys"
chmod 700 "$ROOT/keys"

if [[ -f $KEYSTORE ]]; then
    info "development keystore already exists: $KEYSTORE"
    exit 0
fi

KEYTOOL=""
for candidate in "$CHROMIUM_DIR/third_party/jdk/current/bin/keytool"; do
    if [[ -x $candidate ]]; then
        KEYTOOL=$candidate
        break
    fi
done
if [[ -z $KEYTOOL ]]; then
    KEYTOOL=$(command -v keytool || true)
fi
[[ -n $KEYTOOL ]] || die "keytool not found; install a JDK or fetch Chromium build dependencies first"

PASS=$(openssl rand -base64 32 | tr -d '\n')
umask 077
printf '%s\n' "$PASS" > "$PASSFILE"
chmod 600 "$PASSFILE"

"$KEYTOOL" -genkeypair \
    -keystore "$KEYSTORE" \
    -storetype pkcs12 \
    -alias "$ALIAS" \
    -keyalg RSA \
    -keysize 4096 \
    -sigalg SHA512withRSA \
    -validity 10000 \
    -dname "CN=Graphite Development Key (NOT FOR RELEASE)" \
    -storepass:file "$PASSFILE" \
    -keypass:file "$PASSFILE"

chmod 600 "$KEYSTORE"
info "created development keystore: $KEYSTORE"
warn "this key is not a release identity and must never be published"
