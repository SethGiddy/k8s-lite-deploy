#!/usr/bin/env bash
# Fires concurrent requests at the /work endpoint to generate CPU load
# so the HorizontalPodAutoscaler has something to react to.
set -euo pipefail

URL="${URL:-http://localhost:8080/work?n=8000000}"
DURATION="${DURATION:-90}"
CONCURRENCY="${CONCURRENCY:-10}"

command -v hey >/dev/null 2>&1 && HAVE_HEY=1 || HAVE_HEY=0

if [[ "${HAVE_HEY}" == "1" ]]; then
  echo "==> Using 'hey' to generate load for ${DURATION}s at concurrency ${CONCURRENCY}"
  hey -z "${DURATION}s" -c "${CONCURRENCY}" "${URL}"
else
  echo "==> 'hey' not found, falling back to a simple curl loop for ${DURATION}s"
  end=$((SECONDS + DURATION))
  while [ $SECONDS -lt $end ]; do
    for _ in $(seq 1 "${CONCURRENCY}"); do
      curl -s -o /dev/null "${URL}" &
    done
    wait
  done
fi

echo "==> Load test complete."
