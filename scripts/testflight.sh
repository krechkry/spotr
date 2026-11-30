#!/bin/zsh
# Nahrani Spotru do TestFlightu z Macu: zvysi cislo buildu, vygeneruje projekt, udela archiv a nahraje ho.
#
#   scripts/testflight.sh            archiv + nahrani do App Store Connect
#   scripts/testflight.sh --jen-archiv   jen archiv do ../backups (nic se nenahrava, cislo buildu se nemeni)
#
# Podpis: osobni tym z Config/Local.xcconfig (neni v gitu), automaticke podepisovani.
# Nahrani: API klic z ~/.appstoreconnect/private_keys/AuthKey_<ID>.p8 (nikdy v gitu) a Issuer ID
# v promenne ASC_ISSUER_ID nebo v souboru ~/.appstoreconnect/spotr.env (radek ASC_ISSUER_ID=...).
# Bez nich pouzije ucet prihlaseny v Xcode (Settings > Accounts).
# Export podepisuje rucne (Config/ExportOptions.plist): certifikat Apple Distribution a App Store profily.
set -euo pipefail

cd "$(dirname "$0")/.."
ONLY_ARCHIVE=0
[[ "${1:-}" == "--jen-archiv" ]] && ONLY_ARCHIVE=1

CONFIG=Config/Base.xcconfig
VERSION=$(sed -n 's/^MARKETING_VERSION = //p' "$CONFIG")
BUILD=$(sed -n 's/^CURRENT_PROJECT_VERSION = //p' "$CONFIG")

if [[ $ONLY_ARCHIVE -eq 0 ]]; then
  # Kazde nahrani musi mit vyssi cislo buildu nez to predchozi.
  BUILD=$((BUILD + 1))
  sed -i '' "s/^CURRENT_PROJECT_VERSION = .*/CURRENT_PROJECT_VERSION = $BUILD/" "$CONFIG"
fi

ARCHIVE="../backups/Spotr-$VERSION-build$BUILD.xcarchive"
echo "Spotr $VERSION ($BUILD) -> $ARCHIVE"

xcodegen generate
xcodebuild -project Spotr.xcodeproj -scheme Spotr -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath build/dd-archive \
  -archivePath "$ARCHIVE" archive | grep -E "error:|warning: .*signing|ARCHIVE (SUCCEEDED|FAILED)" || true
[[ -d "$ARCHIVE" ]] || { echo "Archiv se nepovedl."; exit 1; }

if [[ $ONLY_ARCHIVE -eq 1 ]]; then
  echo "Hotovo, jen archiv."
  exit 0
fi

AUTH=()
[[ -z "${ASC_ISSUER_ID:-}" && -f ~/.appstoreconnect/spotr.env ]] && source ~/.appstoreconnect/spotr.env
KEY=$(ls ~/.appstoreconnect/private_keys/AuthKey_*.p8 2>/dev/null | head -1 || true)
if [[ -n "$KEY" && -n "${ASC_ISSUER_ID:-}" ]]; then
  KEY_ID=$(basename "$KEY" .p8 | sed 's/^AuthKey_//')
  AUTH=(-authenticationKeyPath "$KEY" -authenticationKeyID "$KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
fi

xcodebuild -exportArchive -archivePath "$ARCHIVE" \
  -exportOptionsPlist Config/ExportOptions.plist \
  -exportPath build/export "${AUTH[@]}"

rm -rf build/export
echo "Nahrano: Spotr $VERSION ($BUILD). Za 10 az 30 minut se objevi v App Store Connect > TestFlight."
