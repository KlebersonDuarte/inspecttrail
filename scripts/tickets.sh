#!/usr/bin/env bash
# Needs the stack of compose.supportflow.yaml. Stops and starts SupportFlow.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

compose=${COMPOSE:-docker compose -f compose.yaml -f compose.supportflow.yaml}
support_flow=${SUPPORTFLOW_URL:-http://127.0.0.1:5090}
account=${SUPPORTFLOW_ACCOUNT_PASSWORD:-$(saved SUPPORTFLOW_ACCOUNT_PASSWORD)}
account=${account:-local-inspecttrail-account}
run=$(date +%s)

ana=$(token ana)
carla=$(token carla)
as_carla=(-H "Authorization: Bearer $carla" -H 'Content-Type: application/json')
technician=$(call /api/v1/me -H "Authorization: Bearer $ana" | field id)

remote_token() {
  curl -fsS "$support_flow/api/v1/auth/login" -H 'Content-Type: application/json' \
    -d "{\"email\":\"$1@example.com\",\"password\":\"$account\"}" | field accessToken
}
remote() { curl -sS "$support_flow/api/v1/$1" -H "Authorization: Bearer $requester" "${@:2}"; }
remote_total() { remote "tickets?search=$code" | sed -n 's/.*"totalCount":\([0-9]*\).*/\1/p'; }

ticket_of() { call "/api/v1/inspections/$1" "${as_carla[@]}" | grep -o '"tickets":\[{[^]]*'; }
wait_for() {
  local ticket=""
  for _ in $(seq 40); do
    ticket=$(ticket_of "$1")
    [[ "$ticket" != *"\"$2\":\"$3\""* ]] || break
    sleep 1
  done
  check "$4" "$3" "$(field "$2" <<<"$ticket")"
}
retry() { send POST "/tickets/$(ticket_of "$1" | field id)/retry" '{}' >/dev/null; }

fail_again() {
  send_inspection "" ""
  put "/inspections/$inspection/files/$photo" samples/photo.jpg >/dev/null
  contains "$1" '"receipt":{"sequence"' "$(complete)"
}

checklist=$(send POST /checklists "{\"name\":\"Tickets $run\"}" | field id)
prompt="Pin is in place"
answer=$(send PUT "/checklists/$checklist/draft" \
  "{\"version\":1,\"items\":[{\"prompt\":\"$prompt\",\"kind\":\"pass_fail\",\"required\":true,\"critical\":true}]}")
send POST "/checklists/$checklist/publish" "{\"version\":1,\"revision\":\"$(field draftRevision <<<"$answer")\"}" >/dev/null
site=$(send POST /sites "{\"name\":\"Smoke $run\",\"address\":\"1 Test Street\"}" | field id)
equipment=$(send POST /equipment \
  "{\"name\":\"Smoke $run\",\"siteId\":\"$site\",\"checklistId\":\"$checklist\"}" | field id)
code=$(call "/api/v1/equipment/$equipment/label" "${as_carla[@]}" | grep -o 'EQ-[0-9]*' | head -1)
send POST /assignments \
  "{\"equipmentId\":\"$equipment\",\"technicianId\":\"$technician\",\"dueOn\":\"$(date +%F)\"}" >/dev/null
register_phone
read_checklist

$compose stop supportflow >/dev/null 2>&1
fail_again "inspection is accepted while SupportFlow is stopped"
first=$inspection
wait_for "$first" problem unavailable "its ticket waits"
$compose start supportflow >/dev/null 2>&1
for _ in $(seq 40); do requester=$(remote_token inspecttrail 2>/dev/null) && break; sleep 1; done
retry "$first"
wait_for "$first" state opened "it opens when SupportFlow returns"
protocol=$(ticket_of "$first" | field protocol)
check "SupportFlow has one ticket" 1 "$(remote_total)"
contains "the ticket names the inspection" "$first" "$(remote "tickets/$protocol")"
contains "the photo went with it" '.jpg"' "$(remote "tickets/$protocol/attachments")"

MSYS_NO_PATHCONV=1 $compose exec -T postgres psql -q -U postgres -d inspecttrail \
  -c "UPDATE failure_tickets SET state = 'waiting', protocol = NULL, remote_status = NULL, next_attempt_at = now() WHERE inspection_id = '$first'"
wait_for "$first" state opened "a lost answer is asked again"
check "and is the same ticket" "$protocol" "$(ticket_of "$first" | field protocol)"
check "SupportFlow still has one" 1 "$(remote_total)"

fail_again "the same failure arrives again"
wait_for "$inspection" protocol "$protocol" "it joins the open ticket"
check "without a second one" 1 "$(remote_total)"

version() { remote "tickets/$protocol" | field rowVersion; }
row=$(version)
requester=$(remote_token technician)
remote "tickets/$protocol/claim" -H 'Content-Type: application/json' -d "{\"rowVersion\":\"$row\"}" >/dev/null
row=$(version)
contains "a technician resolves it" '"status":"Resolved"' "$(remote "tickets/$protocol/resolve" \
  -H 'Content-Type: application/json' -d "{\"rowVersion\":\"$row\",\"resolution\":\"Pin replaced\"}")"
requester=$(remote_token inspecttrail)

fail_again "the failure returns after the repair"
wait_for "$inspection" state opened "it opens a new ticket"
check "SupportFlow now has two" 2 "$(remote_total)"
contains "the new one mentions the first" "$protocol" "$(remote "tickets/$(ticket_of "$inspection" | field protocol)")"

if ((failures > 0)); then echo "$failures check(s) failed"; exit 1; fi
echo "All checks passed"
