#!/usr/bin/env bash
# Attacks the running system with OWASP ZAP. Use an environment that can be deleted, and only your own.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
compose=${COMPOSE:-docker compose}
target=http://api:8080
port=${ZAP_PORT:-8099}

zap=$(docker run -d --rm --network "$($compose ps --format '{{.Networks}}' api)" -p "127.0.0.1:$port:8090" \
  ghcr.io/zaproxy/zaproxy:2.17.1 zap.sh -daemon -silent -host 0.0.0.0 -port 8090 \
  -config api.disablekey=true -config api.addrs.addr.name='.*' -config api.addrs.addr.regex=true)
trap 'docker stop "$zap" >/dev/null; rm -rf "$work"' EXIT
ask() { curl -fsS -m 60 -H 'Host: zap' "http://127.0.0.1:$port/JSON/$1"; }
number() { sed -n "s/.*\"$1\":\"*\([0-9]*\).*/\1/p"; }
for _ in $(seq 60); do ask core/view/version/ >/dev/null 2>&1 && break; sleep 2; done

# The checks of the system teach ZAP every request, with real tokens and bodies.
printf 'proxy = "http://127.0.0.1:%s"\n' "$port" >"$work/.curlrc"
CURL_HOME=$work API_URL=$target "$(dirname "$0")/smoke.sh" | tail -1

ask "ascan/action/setOptionThreadPerHost/?Integer=4" >/dev/null
ask "ascan/action/setOptionMaxScanDurationInMins/?Integer=${SCAN_MINUTES:-40}" >/dev/null
ask "ascan/action/setOptionMaxRuleDurationInMins/?Integer=1" >/dev/null
# Rules for databases that the project does not have.
ask "ascan/action/disableScanners/?ids=40019,40020,40021,40027" >/dev/null
# Files of the panel, and the emulator that exists only in the demonstration.
ask "ascan/action/excludeFromScan/?regex=$target/(identitytoolkit|www|assets|canvaskit|fonts|firebase|main.dart).*" >/dev/null
ask "ascan/action/scan/?url=$target/&recurse=true" >/dev/null
while [[ $(ask ascan/view/status/ | number status) -lt 100 ]]; do sleep 10; done

ask "ascan/view/scans/"; echo
summary=$(ask "core/view/alertsSummary/?baseurl=$target")
echo "$summary"
curl -fsS -m 60 -H 'Host: zap' "http://127.0.0.1:$port/OTHER/core/other/htmlreport/" -o "${SCAN_REPORT:-$work/report.html}"
errors=$($compose logs api --since 60m 2>&1 | grep -c "An unhandled exception" || true)
check "no attack breaks the server" 0 "$errors"
check "no high finding" 0 "$(number High <<<"$summary")"
((failures == 0))
