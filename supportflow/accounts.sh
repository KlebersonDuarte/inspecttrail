#!/bin/sh
set -eu

request() {
  path=$1 body=$2
  curl -sS -o /tmp/answer -w '%{http_code}' "$SUPPORTFLOW_URL/api/v1/$path" \
    -H 'Content-Type: application/json' -H "Authorization: Bearer ${token:-}" -d "$body"
}

expect() {
  case " $3 " in
    *" $2 "*) echo "$1: $2" ;;
    *) echo "$1 failed: $2 $(cat /tmp/answer)" >&2; exit 1 ;;
  esac
}

code=$(request auth/login "{\"email\":\"admin@example.com\",\"password\":\"$ADMIN_PASSWORD\"}")
expect "administrator signs in" "$code" 200
token=$(sed -n 's/.*"accessToken":"\([^"]*\)".*/\1/p' /tmp/answer)

expect "category" "$(request admin/categories '{"name":"Equipamentos"}')" "201 409"
expect "InspectTrail account" "$(request admin/users \
  "{\"fullName\":\"InspectTrail\",\"email\":\"$ACCOUNT_EMAIL\",\"password\":\"$ACCOUNT_PASSWORD\",\"role\":\"Requester\"}")" "201 409"
expect "technician account" "$(request admin/users \
  "{\"fullName\":\"Demo Technician\",\"email\":\"technician@example.com\",\"password\":\"$ACCOUNT_PASSWORD\",\"role\":\"Technician\"}")" "201 409"
