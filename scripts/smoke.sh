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
for file in main.dart.js firebase/firebase-auth.js canvaskit/canvaskit.wasm assets/AssetManifest.bin assets/NOTICES; do
  check "panel serves $file" 200 "$(curl -s -o /dev/null -w '%{http_code}' "$api/$file")"
done
contains "panel has a content policy" "script-src 'self'" "$(curl -sI "$api/")"
check "unknown API path" 404 "$(curl -s -o /dev/null -w '%{http_code}' "$api/api/v1/unknown")"

if ((failures > 0)); then echo "$failures check(s) failed"; exit 1; fi
echo "All checks passed"
