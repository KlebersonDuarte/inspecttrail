#!/usr/bin/env bash
# Needs the stack of compose.https.yaml. Records both sides of the encryption while the system is used.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
compose=${COMPOSE:-docker compose -f compose.yaml -f compose.https.yaml}
host=https://localhost:${INSPECTTRAIL_HTTPS_PORT:-5443}

proxy=$($compose ps -q https)
MSYS_NO_PATHCONV=1 docker exec "$proxy" cat /data/caddy/pki/authorities/local/root.crt >"$work/root.crt"
trusted=$(cd "$work" && (pwd -W 2>/dev/null || pwd))/root.crt
printf 'cacert = "%s"\nssl-no-revoke\n' "$trusted" >"$work/.curlrc"
docker build -q -t inspecttrail-capture - >/dev/null <<'DOCKERFILE'
FROM alpine:3.23
RUN apk add --no-cache tcpdump
DOCKERFILE

record() {
  MSYS_NO_PATHCONV=1 docker run -d --rm --network "container:$proxy" --cap-add NET_RAW \
    inspecttrail-capture tcpdump -U -s 0 -i any -w - "tcp port $1"
}
outside=$(record 443)
inside=$(record 8080)
docker logs -f "$outside" >"$work/outside.pcap" 2>/dev/null &
docker logs -f "$inside" >"$work/inside.pcap" 2>/dev/null &
sleep 2

if CURL_HOME="$work" API_URL=$host COMPOSE=$compose "$(dirname "$0")/smoke.sh" >"$work/smoke.log"; then
  echo "ok    the system works through the encrypted connection"
else
  cat "$work/smoke.log"; failures=$((failures + 1))
fi
sleep 2
docker stop "$outside" "$inside" >/dev/null
wait

found() { if grep -aq -- "$2" "$work/$1.pcap"; then echo yes; else echo no; fi; }
for secret in "Authorization: Bearer" "Second text" "ana@demo.test" "$password" "siteSignatureAbsence"; do
  check "the recording behind the encryption shows '$secret'" yes "$(found inside "$secret")"
  check "the one between phone and server does not" no "$(found outside "$secret")"
done
[[ -z "${KEEP_CAPTURE:-}" ]] || cp "$work"/*.pcap "$KEEP_CAPTURE"
if ((failures > 0)); then echo "$failures check(s) failed"; exit 1; fi
echo "All checks passed"
