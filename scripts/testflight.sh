#!/bin/zsh
# Nahrani Spotru do TestFlightu z Macu: zvysi cislo buildu, vygeneruje projekt, udela archiv a nahraje ho.
#
#   scripts/testflight.sh            archiv + nahrani do App Store Connect
#   scripts/testflight.sh --jen-archiv   jen archiv do ../backups (nic se nenahrava, cislo buildu se nemeni)
#
# Podpis: osobni tym z Config/Local.xcconfig (neni v gitu), automaticke podepisovani.
# Archiv, export a nahrani: API klic s pravy Admin z ~/.appstoreconnect (ASC_KEY_ID a ASC_ISSUER_ID
# v ~/.appstoreconnect/spotr.env, klic v private_keys/AuthKey_<ID>.p8, nic z toho neni v gitu).
# Admin umi vyrobit i profily s iCloudem, takze neni potreba prihlaseni v Xcode.
# SPOTR_API_KEY=0 misto klice pouzije ucet prihlaseny v Xcode (Settings > Accounts).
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

AUTH=(-allowProvisioningUpdates)
[[ -f ~/.appstoreconnect/spotr.env ]] && source ~/.appstoreconnect/spotr.env
KEY=~/.appstoreconnect/private_keys/AuthKey_${ASC_KEY_ID:-none}.p8
if [[ "${SPOTR_API_KEY:-1}" == "1" && -f "$KEY" && -n "${ASC_ISSUER_ID:-}" ]]; then
  AUTH+=(-authenticationKeyPath "$KEY" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
  echo "Podpis a nahrani pres API klic $ASC_KEY_ID."
else
  echo "Podpis a nahrani pres ucet v Xcode."
fi

xcodegen generate
xcodebuild -project Spotr.xcodeproj -scheme Spotr -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath build/dd-archive \
  -archivePath "$ARCHIVE" "${AUTH[@]}" archive | grep -E "error:|warning: .*signing|ARCHIVE (SUCCEEDED|FAILED)" || true
[[ -d "$ARCHIVE" ]] || { echo "Archiv se nepovedl."; exit 1; }

if [[ $ONLY_ARCHIVE -eq 1 ]]; then
  echo "Hotovo, jen archiv."
  exit 0
fi

xcodebuild -exportArchive -archivePath "$ARCHIVE" \
  -exportOptionsPlist Config/ExportOptions.plist \
  -exportPath build/export "${AUTH[@]}"

rm -rf build/export
echo "Nahrano: Spotr $VERSION ($BUILD). Za 10 az 30 minut se objevi v App Store Connect > TestFlight."
# Beta review: Krystof 2026-12-05 schvalil natrvalo, ze kazdy novy build jde do externi skupiny
# "Spotr Beta" a k Apple beta review (jen TestFlight, ne vydani v App Storu). Po zpracovani (VALID)
# pres API: POST /v1/betaGroups/<id Spotr Beta>/relationships/builds a POST /v1/betaAppReviewSubmissions.
# Postup a stav v docs/app-store.md (Checklist: Beta, krok 9).
echo "Dal: az bude build VALID, pridat ho do skupiny Spotr Beta a poslat k beta review (docs/app-store.md, krok 9)."
