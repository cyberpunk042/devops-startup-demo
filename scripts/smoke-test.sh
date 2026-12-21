#!/usr/bin/env bash
# Smoke test a freshly deployed revision before it receives traffic.
#
#   scripts/smoke-test.sh BASE_URL
#
# Checks, with retries while the revision warms up:
#   1. GET  BASE_URL/healthz   → HTTP 200
#   2. GET  BASE_URL/          → HTTP 2xx/3xx
#
# Optional environment:
#   SMOKE_BEARER_TOKEN   sent as "Authorization: Bearer …" (services that require IAM auth)
#   SMOKE_ATTEMPTS       default 10
#   SMOKE_DELAY_SECONDS  default 6
set -euo pipefail

base_url="${1:?usage: smoke-test.sh BASE_URL}"
base_url="${base_url%/}"
attempts="${SMOKE_ATTEMPTS:-10}"
delay="${SMOKE_DELAY_SECONDS:-6}"

curl_args=(--silent --show-error --output /dev/null --write-out '%{http_code}' --max-time 10)
if [[ -n "${SMOKE_BEARER_TOKEN:-}" ]]; then
  curl_args+=(--header "Authorization: Bearer ${SMOKE_BEARER_TOKEN}")
fi

# check PATH PATTERN — retries until the status code matches PATTERN.
check() {
  local path="$1" pattern="$2" code=""
  for ((i = 1; i <= attempts; i++)); do
    code="$(curl "${curl_args[@]}" "${base_url}${path}" || true)"
    if [[ "$code" =~ $pattern ]]; then
      echo "ok   ${path} → ${code} (attempt ${i})"
      return 0
    fi
    echo "wait ${path} → ${code:-no response} (attempt ${i}/${attempts})"
    sleep "$delay"
  done
  echo "::error title=smoke-test::${path} never matched ${pattern} (last: ${code:-no response})"
  return 1
}

check /healthz '^200$'
check / '^[23][0-9][0-9]$'
echo "Smoke test passed for ${base_url}"
