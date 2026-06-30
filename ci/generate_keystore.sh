#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# ci/generate_keystore.sh
#
# Run ONCE locally to create a persistent release-grade debug keystore.
# Prints the base64-encoded keystore and the three GitHub secrets you need.
#
# Usage:
#   bash ci/generate_keystore.sh
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

KEYSTORE="debug.keystore"
ALIAS="androiddebugkey"
PASS="android"

echo "Generating keystore: $KEYSTORE"

keytool -genkey -v \
  -keystore "$KEYSTORE" \
  -alias "$ALIAS" \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -storepass "$PASS" -keypass "$PASS" \
  -dname "CN=Android Debug,O=Android,C=US" \
  -noprompt

echo ""
echo "═══════════════════════════════════════════════════════════════"
echo " Add these three secrets to your GitHub repo:"
echo " (Settings → Secrets and variables → Actions → New secret)"
echo "═══════════════════════════════════════════════════════════════"
echo ""
echo "  Name : KEYSTORE_BASE64"
echo "  Value: $(base64 -w0 "$KEYSTORE")"
echo ""
echo "  Name : KEYSTORE_PASS"
echo "  Value: $PASS"
echo ""
echo "  Name : KEYSTORE_USER"
echo "  Value: $ALIAS"
echo ""
echo "═══════════════════════════════════════════════════════════════"
echo " Then update the workflow to restore the keystore from secrets."
echo " See ci/README.md for full instructions."
echo "═══════════════════════════════════════════════════════════════"
