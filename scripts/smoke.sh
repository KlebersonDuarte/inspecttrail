#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"
docker build -q --target verify -t inspecttrail-verify . >/dev/null

ana=$(token ana)
carla=$(token carla)
guest=$(token guest)
as_carla=(-H "Authorization: Bearer $carla" -H 'Content-Type: application/json')

answer=$(call "/www.googleapis.com/identitytoolkit/v3/relyingparty/verifyPassword?key=local" \
  -H 'Content-Type: application/json' \
  -d "{\"email\":\"ana@demo.test\",\"password\":\"$password\",\"returnSecureToken\":true}")
check "the Android library signs in" 200 "$(status "$answer")"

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
run=$(date +%s)

checklist=$(send POST /checklists "{\"name\":\"Smoke $run\"}" | field id)
items='[{"prompt":"First text","kind":"pass_fail","required":true}]'
answer=$(send PUT "/checklists/$checklist/draft" "{\"version\":1,\"items\":$items}")
check "draft is saved" 200 "$(status "$answer")"
check "a draft changed by someone else is not published" draft_changed \
  "$(field code <<<"$(send POST "/checklists/$checklist/publish" '{"version":1,"revision":"other"}')")"
publish() { send POST "/checklists/$checklist/publish" "{\"version\":$1,\"revision\":\"$(field draftRevision <<<"$answer")\"}"; }
check "version 1 is published" 200 "$(status "$(publish 1)")"
answer=$(send PUT "/checklists/$checklist/draft" "{\"version\":1,\"items\":[]}")
check "published version does not change" 409 "$(status "$answer")"
check "published version refusal code" version_already_published "$(field code <<<"$answer")"
answer=$(send PUT "/checklists/$checklist/draft" "{\"version\":2,\"items\":${items/First/Second}}")
answer=$(publish 2)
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

verify() {
  MSYS_NO_PATHCONV=1 docker run --rm -v "$(cd "$work" && (pwd -W 2>/dev/null || pwd)):/work:ro" \
    inspecttrail-verify --server-key /work/server.pem "/work/$1" 2>&1
}

register_phone
prompt="Second text"
read_checklist

send_inspection "" ""
answer=$(<"$work/answer")
check "sealed inspection is stored" 200 "$(status "$answer")"
contains "server asks for the photo" "$photo" "$(sed 's/.*missingFiles//' <<<"$answer")"
contains "supervisor sees that it is still arriving" "$inspection" "$(call /api/v1/inspections/arriving "${as_carla[@]}")"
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

contains "every stored seal is whole" ", 0 problems." \
  "$(MSYS_NO_PATHCONV=1 ${COMPOSE:-docker compose} exec -T api dotnet InspectTrail.Api.dll verify-store 2>&1 | tail -1)"

as_ana=(-H "Authorization: Bearer $ana" -H 'Content-Type: application/json')
address='{"installationId":"smoke-installation"}'
check "phone leaves its address for notifications" 200 \
  "$(status "$(call /api/v1/notifications/phone -X PUT "${as_ana[@]}" -d "$address")")"
check "and takes it back" 200 "$(status "$(call /api/v1/notifications/phone/forget -X POST "${as_ana[@]}" -d "$address")")"
check "supervisor reads the tickets" 200 "$(status "$(call /api/v1/tickets "${as_carla[@]}")")"
check "technician does not read them" 403 "$(status "$(call /api/v1/tickets "${as_ana[@]}")")"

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
