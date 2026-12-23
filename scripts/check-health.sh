#!/usr/bin/env bash
set -euo pipefail

url="${1:?Supply a health endpoint URL}"
expected_body="${2-ok}"
expected_status="${3:-200}"

for ((attempt = 1; attempt <= 30; attempt++)); do
  if response="$(curl --fail --silent --connect-timeout 3 --max-time 5 --write-out '\n%{http_code}' "$url")" &&
     [[ "$response" == "$expected_body"$'\n'"$expected_status" ]]; then
    echo "Health check passed for $url"
    exit 0
  fi
  sleep 2
done

echo "Health check did not return the expected response (HTTP $expected_status) for $url" >&2
exit 1
