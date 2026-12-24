# Shared by the scripts that check the complete system.
api=${API_URL:-http://127.0.0.1:${INSPECTTRAIL_PORT:-5080}}
saved() { [[ ! -f .env ]] || sed -n "s/^$1=//p" .env | tr -d '\r'; }
password=${DEMO_PASSWORD:-$(saved DEMO_PASSWORD)}
password=${password:-inspect-demo}
failures=0

check() {
  if [[ "$2" == "$3" ]]; then echo "ok    $1"; else echo "FAIL  $1: expected '$2', got '$3'"; failures=$((failures + 1)); fi
}

contains() {
  if [[ "$3" == *"$2"* ]]; then echo "ok    $1"; else echo "FAIL  $1: '$2' not found"; failures=$((failures + 1)); fi
}

field() { sed -n "s/.*\"$1\": *\"\([^\"]*\)\".*/\1/p" | head -1; }

token() {
  curl -fsS "$api/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=local" \
    -H 'Content-Type: application/json' \
    -d "{\"email\":\"$1@demo.test\",\"password\":\"$password\",\"returnSecureToken\":true}" | field idToken
}

call() { curl -sS -w '\n%{http_code}' "$api$1" "${@:2}"; }
status() { tail -1 <<<"$1"; }
send() { call "/api/v1$2" -X "$1" "${as_carla[@]}" -d "$3"; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sha() { openssl dgst -sha256 -r "$1" | cut -d' ' -f1; }
uuid() { openssl rand -hex 16 | sed -E 's/(.{8})(.{4}).(.{3}).(.{3})(.{12})/\1-\2-4\3-8\4-\5/'; }
put() { call "/api/v1$1" -X PUT -H "Authorization: Bearer $ana" --data-binary "@$2" "${@:3}"; }

register_phone() {
  openssl ecparam -name prime256v1 -genkey -noout -out "$work/phone.pem"
  openssl pkey -in "$work/phone.pem" -pubout -outform DER -out "$work/phone.der"
  local answer
  answer=$(call /api/v1/devices -H "Authorization: Bearer $ana" -H 'Content-Type: application/json' \
    -d "{\"publicKey\":\"$(openssl base64 -A -in "$work/phone.der")\",\"model\":\"Smoke\"}")
  check "phone key is registered" "$(sha "$work/phone.der")" "$(field keySha256 <<<"$answer")"
  check "supervisor accepts the phone" 200 "$(status "$(send POST "/devices/$(field id <<<"$answer")/restore" '{}')")"
}

read_checklist() {
  published=$(call /api/v1/sync -H "Authorization: Bearer $ana" \
    | grep -o "{[^{}]*\"checklistId\":\"$checklist\"[^{}]*\"items\":\[{[^}]*}")
  question=$(field id <<<"${published#*items}")
}

json_text() { if [[ -n "$1" ]]; then echo "\"$1\""; else echo null; fi; }

send_inspection() {
  inspection=$(uuid) photo=$(uuid)
  cat >"$work/inspection.json" <<JSON
{"formatVersion":3,"inspectionId":"$inspection","assignmentId":$(json_text "$1"),"correctionOf":$(json_text "$2"),
"equipment":{"id":"$equipment","code":"$code","name":"Smoke $run",
"site":{"id":"$site","name":"Smoke $run"}},
"checklist":{"versionId":"$(field versionId <<<"$published")","number":$(sed -n 's/.*"number": *\([0-9]*\).*/\1/p' <<<"${published%%"items"*}")},"technicianId":"$technician",
"deviceKeySha256":"$(sha "$work/phone.der")","startedAt":"$(date -u +%FT%TZ)","finishedAt":"$(date -u +%FT%TZ)",
"result":"failed","answers":[{"itemId":"$question","prompt":"$prompt","value":"fail",
"notApplicable":false,"note":"","failed":true}],"siteSignature":null,"siteSignatureAbsence":"Automatic check",
"files":[{"id":"$photo","itemId":"$question","kind":"photo","type":"image/jpeg",
"size":$(wc -c <samples/photo.jpg | tr -d ' '),"sha256":"$(sha samples/photo.jpg)"}]}
JSON
  openssl dgst -sha256 -sign "$work/phone.pem" -out "$work/seal" "$work/inspection.json"
  put "/inspections/$inspection" "$work/inspection.json" \
    -H "X-Signature: $(openssl base64 -A -in "$work/seal")" >"$work/answer"
}

complete() { call "/api/v1/inspections/$inspection/complete" -X POST -H "Authorization: Bearer $ana"; }
