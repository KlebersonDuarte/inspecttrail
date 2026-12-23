#!/usr/bin/env bash
set -euo pipefail

api=${API_URL:-http://127.0.0.1:5080}
sign_in=${SIGN_IN_URL:-http://127.0.0.1:9099}
password=${DEMO_PASSWORD:-inspect-demo}
failures=0

check() {
  if [[ "$2" == "$3" ]]; then echo "ok    $1"; else echo "FAIL  $1: expected '$2', got '$3'"; failures=$((failures + 1)); fi
}

contains() {
  if [[ "$3" == *"$2"* ]]; then echo "ok    $1"; else echo "FAIL  $1: '$2' not found"; failures=$((failures + 1)); fi
}

field() { sed -n "s/.*\"$1\": *\"\([^\"]*\)\".*/\1/p" | head -1; }

token() {
  curl -fsS "$sign_in/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=local" \
    -H 'Content-Type: application/json' \
    -d "{\"email\":\"$1@demo.test\",\"password\":\"$password\",\"returnSecureToken\":true}" | field idToken
}

call() { curl -sS -w '\n%{http_code}' "$api$1" "${@:2}"; }
status() { tail -1 <<<"$1"; }

ana=$(token ana)
carla=$(token carla)
guest=$(token guest)

answer=$(call /api/v1/me)
check "no token is refused" 401 "$(status "$answer")"
check "refusal has a stable code" invalid_token "$(field code <<<"$answer")"

answer=$(call /api/v1/me -H "Authorization: Bearer $ana")
check "technician sees the profile" 200 "$(status "$answer")"
check "technician role" technician "$(field role <<<"$answer")"

answer=$(call /api/v1/users -H "Authorization: Bearer $ana")
check "technician does not list users" 403 "$(status "$answer")"
check "role refusal code" role_not_allowed "$(field code <<<"$answer")"

answer=$(call /api/v1/users -H "Authorization: Bearer $carla")
check "supervisor lists users" 200 "$(status "$answer")"

answer=$(call /api/v1/me -H "Authorization: Bearer $guest")
check "unregistered account is refused" 403 "$(status "$answer")"
check "unregistered refusal code" user_not_registered "$(field code <<<"$answer")"

check "panel opens" 200 "$(curl -s -o /dev/null -w '%{http_code}' "$api/")"
as_carla=(-H "Authorization: Bearer $carla" -H 'Content-Type: application/json')
send() { call "/api/v1$2" -X "$1" "${as_carla[@]}" -d "$3"; }
run=$(date +%s)

checklist=$(send POST /checklists "{\"name\":\"Smoke $run\"}" | field id)
items='[{"prompt":"First text","kind":"pass_fail","required":true}]'
check "draft is saved" 200 "$(status "$(send PUT "/checklists/$checklist/draft" "{\"version\":1,\"items\":$items}")")"
check "version 1 is published" 200 "$(status "$(send POST "/checklists/$checklist/publish" '{"version":1}')")"
answer=$(send PUT "/checklists/$checklist/draft" "{\"version\":1,\"items\":[]}")
check "published version does not change" 409 "$(status "$answer")"
check "published version refusal code" version_already_published "$(field code <<<"$answer")"
send PUT "/checklists/$checklist/draft" "{\"version\":2,\"items\":${items/First/Second}}" >/dev/null
answer=$(send POST "/checklists/$checklist/publish" '{"version":2}')
contains "version 2 has the new text" "Second text" "$answer"
contains "version 1 keeps the old text" "First text" "$answer"

site=$(send POST /sites "{\"name\":\"Smoke $run\",\"address\":\"1 Test Street\"}" | field id)
equipment=$(send POST /equipment \
  "{\"name\":\"Smoke $run\",\"siteId\":\"$site\",\"checklistId\":\"$checklist\"}" | field id)
code=$(call "/api/v1/equipment/$equipment/label" "${as_carla[@]}" | grep -o 'EQ-[0-9]*' | head -1)
contains "label is an SVG" "<svg" "$(call "/api/v1/equipment/$equipment/label" "${as_carla[@]}")"

technician=$(call /api/v1/me -H "Authorization: Bearer $ana" | field id)
order="{\"equipmentId\":\"$equipment\",\"technicianId\":\"$technician\",\"dueOn\":\"$(date +%F)\"}"
answer=$(send POST /assignments "$order")
check "inspection is assigned" 201 "$(status "$answer")"
assignment=$(field id <<<"$answer")
check "repeated assignment is refused" 409 "$(status "$(send POST /assignments "$order")")"
contains "technician sees the assignment" "$assignment" \
  "$(call /api/v1/sync -H "Authorization: Bearer $ana")"
version=$(curl -sD - -o /dev/null "$api/api/v1/sync" -H "Authorization: Bearer $ana" | tr -d '\r' | sed -n 's/^[Ee][Tt]ag: *//p')
check "unchanged phone data is not sent again" 304 \
  "$(status "$(call /api/v1/sync -H "Authorization: Bearer $ana" -H "If-None-Match: $version")")"
check "supervisor reads received inspections" 200 "$(status "$(call /api/v1/inspections "${as_carla[@]}")")"
check "technician does not read them" 403 "$(status "$(call /api/v1/inspections -H "Authorization: Bearer $ana")")"
answer=$(call "/api/v1/inspections/$equipment" -X PUT -H "Authorization: Bearer $ana" --data-binary 'not a document')
check "unreadable inspection is refused" document_unreadable "$(field code <<<"$answer")"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sha() { openssl dgst -sha256 -r "$1" | cut -d' ' -f1; }
uuid() { openssl rand -hex 16 | sed -E 's/(.{8})(.{4}).(.{3}).(.{3})(.{12})/\1-\2-4\3-8\4-\5/'; }
put() { call "/api/v1$1" -X PUT -H "Authorization: Bearer $ana" --data-binary "@$2" "${@:3}"; }
verify() {
  MSYS_NO_PATHCONV=1 docker run --rm -v "$(cd "$work" && (pwd -W 2>/dev/null || pwd)):/work:ro" \
    inspecttrail-verify --server-key /work/server.pem "/work/$1" 2>&1
}

openssl ecparam -name prime256v1 -genkey -noout -out "$work/phone.pem"
openssl pkey -in "$work/phone.pem" -pubout -outform DER -out "$work/phone.der"
answer=$(call /api/v1/devices -H "Authorization: Bearer $ana" -H 'Content-Type: application/json' \
  -d "{\"publicKey\":\"$(openssl base64 -A -in "$work/phone.der")\",\"model\":\"Smoke\"}")
check "phone key is registered" "$(sha "$work/phone.der")" "$(field keySha256 <<<"$answer")"
check "supervisor accepts the phone" 200 "$(status "$(send POST "/devices/$(field id <<<"$answer")/restore" '{}')")"

published=$(call /api/v1/sync -H "Authorization: Bearer $ana" \
  | grep -o "{[^{}]*\"checklistId\":\"$checklist\"[^{}]*\"items\":\[{[^}]*}")
question=$(field id <<<"${published#*items}")
json_text() { if [[ -n "$1" ]]; then echo "\"$1\""; else echo null; fi; }

send_inspection() {
  inspection=$(uuid) photo=$(uuid)
  cat >"$work/inspection.json" <<JSON
{"formatVersion":3,"inspectionId":"$inspection","assignmentId":$(json_text "$1"),"correctionOf":$(json_text "$2"),
"equipment":{"id":"$equipment","code":"$code","name":"Smoke $run",
"site":{"id":"$site","name":"Smoke $run"}},
"checklist":{"versionId":"$(field versionId <<<"$published")","number":2},"technicianId":"$technician",
"deviceKeySha256":"$(sha "$work/phone.der")","startedAt":"$(date -u +%FT%TZ)","finishedAt":"$(date -u +%FT%TZ)",
"result":"failed","answers":[{"itemId":"$question","prompt":"Second text","value":"fail",
"notApplicable":false,"note":"","failed":true}],"siteSignature":null,"siteSignatureAbsence":"Automatic check",
"files":[{"id":"$photo","itemId":"$question","kind":"photo","type":"image/jpeg",
"size":$(wc -c <samples/photo.jpg | tr -d ' '),"sha256":"$(sha samples/photo.jpg)"}]}
JSON
  openssl dgst -sha256 -sign "$work/phone.pem" -out "$work/seal" "$work/inspection.json"
  put "/inspections/$inspection" "$work/inspection.json" \
    -H "X-Signature: $(openssl base64 -A -in "$work/seal")" >"$work/answer"
}

send_inspection "" ""
answer=$(<"$work/answer")
check "sealed inspection is stored" 200 "$(status "$answer")"
contains "server asks for the photo" "$photo" "$(sed 's/.*missingFiles//' <<<"$answer")"
contains "supervisor sees that it is still arriving" "$inspection" "$(call /api/v1/inspections/arriving "${as_carla[@]}")"
complete() { call "/api/v1/inspections/$inspection/complete" -X POST -H "Authorization: Bearer $ana"; }
check "inspection without its photo is not complete" files_missing "$(field code <<<"$(complete)")"
check "photo is stored" 200 "$(status "$(put "/inspections/$inspection/files/$photo" samples/photo.jpg)")"
contains "completion returns a receipt" '"receipt":{"sequence"' "$(complete)"

curl -fsS "$api/.well-known/inspecttrail-key.pem" -o "$work/server.pem"
curl -fsS "$api/api/v1/inspections/$inspection/package" "${as_carla[@]}" -o "$work/evidence.zip"
contains "independent verifier accepts the package" AUTHENTIC "$(verify evidence.zip || true)"
sed 's/"value":"fail"/"value":"pass"/' "$work/evidence.zip" >"$work/changed.zip"
answer=$(verify changed.zip || true)
contains "independent verifier refuses a changed answer" CHANGED "$answer"
contains "and names what changed" "FAILED  The answers" "$answer"

returned=$inspection
back="{\"reason\":\"Photograph it again\",\"technicianId\":\"$technician\",\"dueOn\":\"$(date +%F)\"}"
check "technician does not review" 403 \
  "$(status "$(call "/api/v1/inspections/$returned/approve" -X POST -H "Authorization: Bearer $ana")")"
check "inspection is returned" 200 "$(status "$(send POST "/inspections/$returned/return" "$back")")"
check "the decision is final" already_reviewed "$(field code <<<"$(send POST "/inspections/$returned/approve" '{}')")"
answer=$(call /api/v1/sync -H "Authorization: Bearer $ana" | grep -o "{[^{}]*\"correctionOf\":\"$returned\"[^{}]*}")
contains "technician receives the reason" "Photograph it again" "$answer"
send_inspection "$(field id <<<"$answer")" "$returned"
check "correction is stored" 200 "$(status "$(<"$work/answer")")"
check "its photo is stored" 200 "$(status "$(put "/inspections/$inspection/files/$photo" samples/photo.jpg)")"
contains "correction returns a receipt" '"receipt":{"sequence"' "$(complete)"
contains "returned inspection leads to it" "$inspection" "$(call "/api/v1/inspections/$returned" "${as_carla[@]}")"
check "correction is approved" 200 "$(status "$(send POST "/inspections/$inspection/approve" '{}')")"
curl -fsS "$api/api/v1/inspections/$inspection/package" "${as_carla[@]}" -o "$work/correction.zip"
contains "independent verifier accepts the correction" AUTHENTIC "$(verify correction.zip || true)"
curl -fsS "$api/api/v1/inspections/$inspection/report?timeZone=America/Sao_Paulo" "${as_carla[@]}" -o "$work/report.pdf"
check "report is a PDF" "%PDF-" "$(head -c 5 "$work/report.pdf")"
[[ -z "${KEEP_REPORT:-}" ]] || cp "$work/report.pdf" "$KEEP_REPORT"

contains "every stored seal is whole" "0 problems" \
  "$(MSYS_NO_PATHCONV=1 ${COMPOSE:-docker compose} exec -T api dotnet InspectTrail.Api.dll verify-store 2>&1 | tail -1)"

check "supervisor does not download phone data" 403 "$(status "$(call /api/v1/sync "${as_carla[@]}")")"
check "inspection is cancelled" 200 "$(status "$(send POST "/assignments/$assignment/cancel" '{}')")"
check "cancelling can be undone" open "$(field status <<<"$(send POST "/assignments/$assignment/reopen" '{}')")"
check "and cancelled again" 200 "$(status "$(send POST "/assignments/$assignment/cancel" '{}')")"
send PATCH "/equipment/$equipment" '{"active":false}' >/dev/null

for file in main.dart.js firebase/firebase-auth.js canvaskit/canvaskit.wasm assets/AssetManifest.bin assets/NOTICES \
  verify/inspecttrail_verifier_bg.wasm assets/assets/fonts/Archivo.ttf fonts/LICENSE.txt \
  "$(sed -n '1s/.* //p' app/web/fonts/SHA256SUMS | sed 's#^#fonts/#')"; do
  check "panel serves $file" 200 "$(curl -s -o /dev/null -w '%{http_code}' "$api/$file")"
done
contains "panel takes emoji from its own server" "fontFallbackBaseUrl: 'fonts/'" "$(curl -s "$api/flutter_bootstrap.js")"
contains "verifier page opens" "Was this inspection changed?" "$(curl -s "$api/verify")"
contains "panel has a content policy" "script-src 'self'" "$(curl -sI "$api/")"
check "unknown API path" 404 "$(curl -s -o /dev/null -w '%{http_code}' "$api/api/v1/unknown")"

if ((failures > 0)); then echo "$failures check(s) failed"; exit 1; fi
echo "All checks passed"
