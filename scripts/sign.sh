#!/bin/sh
set -eu

APP="${1:?kullanım: sign.sh <Molt.app>}"
IDENTITY="${SIGN_IDENTITY:-}"
ENTITLEMENTS="$(cd "$(dirname "$0")" && pwd)/filee-cli.entitlements"
ENGINE="$APP/Contents/Resources/engine"

[ -d "$APP" ] || { echo "Bulunamadı: $APP"; exit 1; }

xattr -cr "$APP"

if [ -z "$IDENTITY" ]; then
    if [ -d "$ENGINE" ]; then
        find "$ENGINE" -type f | awk '{ print length, $0 }' | sort -rn | cut -d' ' -f2- |
            while IFS= read -r file; do
                codesign --force --sign - "$file" >/dev/null 2>&1 || true
            done
    fi
    if ! log="$(codesign --force --sign - "$APP" 2>&1)"; then
        echo "! codesign başarısız ($(printf '%s\n' "$log" | tail -1)), kurulumda tekrar denenecek"
    fi
    exit 0
fi

sign() {
    codesign --force --sign "$IDENTITY" --options runtime --timestamp "$@"
}

if [ -d "$ENGINE" ]; then
    find "$ENGINE" -type f ! -path "$ENGINE/filee-cli" | awk '{ print length, $0 }' | sort -rn | cut -d' ' -f2- |
        while IFS= read -r file; do
            case "$(file -b "$file")" in
                *Mach-O*) sign "$file" ;;
            esac
        done
    sign --entitlements "$ENTITLEMENTS" "$ENGINE/filee-cli"
fi
xattr -cr "$APP"
sign "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
