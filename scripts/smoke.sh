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
check "supervisor does not download phone data" 403 "$(status "$(call /api/v1/sync "${as_carla[@]}")")"
check "inspection is cancelled" 200 "$(status "$(send POST "/assignments/$assignment/cancel" '{}')")"
send PATCH "/equipment/$equipment" '{"active":false}' >/dev/null

for file in main.dart.js firebase/firebase-auth.js canvaskit/canvaskit.wasm assets/AssetManifest.bin assets/NOTICES; do
  check "panel serves $file" 200 "$(curl -s -o /dev/null -w '%{http_code}' "$api/$file")"
done
contains "panel has a content policy" "script-src 'self'" "$(curl -sI "$api/")"
check "unknown API path" 404 "$(curl -s -o /dev/null -w '%{http_code}' "$api/api/v1/unknown")"

if ((failures > 0)); then echo "$failures check(s) failed"; exit 1; fi
echo "All checks passed"
