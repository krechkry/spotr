#!/bin/zsh
# Posle build Spotru testerum v externi skupine "Spotr Beta" (verejny odkaz) a k Apple beta review.
# Krystof to 2026-12-05 schvalil natrvalo pro kazdy novy build (jen beta review v TestFlightu,
# ne vydani v App Storu). Pousti ho scripts/testflight.sh po nahrani, jde i rucne:
#
#   scripts/beta-review.sh 27      pocka, az bude build 27 zpracovany (VALID), prida ho do skupiny
#                                  a odesle k beta review
#
# Klic: ASC_KEY_ID a ASC_ISSUER_ID z ~/.appstoreconnect/spotr.env, nic z toho neni v gitu.
set -euo pipefail
cd "$(dirname "$0")/.."
BUILD=${1:?Chybi cislo buildu, napr. scripts/beta-review.sh 27}
APP_ID=6841061028
GROUP_NAME="Spotr Beta"
[[ -f ~/.appstoreconnect/spotr.env ]] && source ~/.appstoreconnect/spotr.env
export ASC_KEY_ID ASC_ISSUER_ID

api() { # api METODA CESTA [JSON]
  local token; token=$(swift scripts/asc-jwt.swift)
  if [[ -n "${3:-}" ]]; then
    curl -sS -g -X "$1" "https://api.appstoreconnect.apple.com$2" -H "Authorization: Bearer $token" -H "Content-Type: application/json" --data "$3"
  else
    curl -sS -g -X "$1" "https://api.appstoreconnect.apple.com$2" -H "Authorization: Bearer $token"
  fi
}
field() { python3 -c "import sys,json; d=json.load(sys.stdin); print($1)"; }

echo "Cekam, az Apple zpracuje build $BUILD (obvykle 5 az 30 minut)..."
for i in {1..90}; do
  STATE=$(api GET "/v1/builds?filter[app]=$APP_ID&filter[version]=$BUILD&fields[builds]=processingState" | field 'd["data"][0]["id"]+" "+d["data"][0]["attributes"]["processingState"] if d.get("data") else "- NONE"' 2>/dev/null || echo "- ERR")
  BUILD_ID=${STATE%% *}; STATE=${STATE##* }
  [[ "$STATE" == VALID ]] && break
  [[ "$STATE" == FAILED || "$STATE" == INVALID ]] && { echo "Build $BUILD je $STATE, k review nic neposilam."; exit 1; }
  sleep 60
done
[[ "$STATE" == VALID ]] || { echo "Build $BUILD neni ani po 90 minutach zpracovany, zkus to pozdeji znovu."; exit 1; }

GROUP_ID=$(api GET "/v1/apps/$APP_ID/betaGroups?fields[betaGroups]=name,isInternalGroup" | field "next(x['id'] for x in d['data'] if x['attributes']['name']=='$GROUP_NAME')")
api POST "/v1/betaGroups/$GROUP_ID/relationships/builds" "{\"data\":[{\"type\":\"builds\",\"id\":\"$BUILD_ID\"}]}" >/dev/null
echo "Build $BUILD pridany do skupiny $GROUP_NAME."

RESULT=$(api POST /v1/betaAppReviewSubmissions "{\"data\":{\"type\":\"betaAppReviewSubmissions\",\"relationships\":{\"build\":{\"data\":{\"type\":\"builds\",\"id\":\"$BUILD_ID\"}}}}}" \
  | field 'd["data"]["attributes"]["betaReviewState"] if "data" in d else "; ".join(e.get("detail","") for e in d.get("errors",[]))')
echo "Beta review buildu $BUILD: $RESULT"
