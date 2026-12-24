#!/usr/bin/env bash
# Leaves thousands of inspections. Use an environment that can be deleted.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
folder=$(cd "$(dirname "$0")/../load" && (pwd -W 2>/dev/null || pwd))
compose=${COMPOSE:-docker compose}

echo "Memory before"
memory() { docker stats --no-stream --format '{{.Name}} {{.MemUsage}}' $($compose ps -q); }
memory
MSYS_NO_PATHCONV=1 docker run --rm -v "$folder:/load:ro" --network "$($compose ps --format '{{.Networks}}' api)" \
  -e API_URL=http://api:8080 -e DEMO_PASSWORD="$password" ${DURATION:+-e DURATION="$DURATION"} \
  grafana/k6:2.4.0 run --quiet /load/submissions.js || result=$?
echo "Memory after"
memory
exit "${result:-0}"
