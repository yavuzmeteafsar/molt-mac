#!/bin/sh
set -eu

DMG="${1:?kullanım: notarize.sh <Molt.dmg>}"
[ -f "$DMG" ] || { echo "Bulunamadı: $DMG"; exit 1; }

if [ -n "${NOTARY_PROFILE:-}" ]; then
    set -- --keychain-profile "$NOTARY_PROFILE"
else
    : "${NOTARY_APPLE_ID:?NOTARY_APPLE_ID ya da NOTARY_PROFILE gerekli}"
    : "${NOTARY_PASSWORD:?NOTARY_PASSWORD gerekli}"
    : "${NOTARY_TEAM_ID:?NOTARY_TEAM_ID gerekli}"
    set -- --apple-id "$NOTARY_APPLE_ID" --password "$NOTARY_PASSWORD" --team-id "$NOTARY_TEAM_ID"
fi
TIMEOUT="${NOTARY_TIMEOUT:-3h}"

echo "▸ Notarize: $DMG"
SUBMIT="$(xcrun notarytool submit "$DMG" "$@" --output-format json)"
printf '%s\n' "$SUBMIT"
ID="$(printf '%s' "$SUBMIT" | plutil -extract id raw -o - -)" || { echo "notarytool returned no submission id"; exit 1; }
echo "Submission id: $ID"

xcrun notarytool wait "$ID" "$@" --timeout "$TIMEOUT" || true
STATUS="$(xcrun notarytool info "$ID" "$@" --output-format json | plutil -extract status raw -o - -)" || STATUS="unknown"
case "$STATUS" in
    Accepted) ;;
    "In Progress")
        echo "Notarization still in progress after $TIMEOUT: $ID"
        exit 1
        ;;
    *)
        xcrun notarytool log "$ID" "$@" || true
        echo "Notarization ended with '$STATUS': $ID"
        exit 1
        ;;
esac

xcrun stapler staple "$DMG"
xcrun stapler validate "$DMG"
spctl -a -vv -t open --context context:primary-signature "$DMG"
MOUNT="$(mktemp -d)"
hdiutil attach -nobrowse -readonly -mountpoint "$MOUNT" "$DMG" >/dev/null
spctl -a -vv -t exec "$MOUNT/Molt.app"
hdiutil detach "$MOUNT" >/dev/null
echo "✓ Notarized: $DMG"
