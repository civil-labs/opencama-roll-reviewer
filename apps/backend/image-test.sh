#!/bin/sh
# Checks that a Roll Reviewer backend image starts and answers:
#
#   sh apps/backend/image-test.sh IMAGE
#
# It runs IMAGE with synthetic settings on a random local port, and removes the
# container afterwards. No Valkey, OPA or identity provider runs, so only routes
# that need none are checked. Exits 0 if all pass, 1 if any failed, 2 on a usage
# error. Needs only docker and curl.
set -eu

[ "$#" -eq 1 ] || { echo "usage: image-test.sh IMAGE" >&2; exit 2; }
image=$1

work=$(mktemp -d)
container=""
cleanup() {
  [ -n "$container" ] && docker rm -f "$container" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

failed=0
# expect DESCRIPTION ACTUAL WANTED
expect() {
  if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2', want '$3'"; failed=1; fi
}

# The identity provider's URL is the one required setting without a default.
rc=0
timeout 30 docker run --rm "$image" > "$work/log" 2>&1 || rc=$?
expect "exits without OC_RR_OIDC_ISSUER" "$rc" 1
if grep -q OC_RR_OIDC_ISSUER "$work/log"; then
  echo "ok   names the missing setting"
else
  echo "FAIL the log doesn't name OC_RR_OIDC_ISSUER"; failed=1
fi

container=$(docker run -d -p 127.0.0.1::4310 \
  -e OC_RR_OIDC_ISSUER=https://idp.example.test "$image")
port=$(docker port "$container" 4310/tcp | head -n 1 | sed 's/.*://')
base="http://127.0.0.1:$port"

i=0
until curl -fs -o "$work/health" "$base/api/health"; do
  i=$((i + 1))
  if [ "$i" -ge 30 ]; then
    echo "FAIL: no answer from $base/api/health after 30 s" >&2
    docker logs "$container" >&2 || true
    exit 1
  fi
  sleep 1
done
if grep -q '"status":"ok"' "$work/health"; then
  echo "ok   /api/health"
else
  echo "FAIL /api/health: $(cat "$work/health")"; failed=1
fi

status() { curl -s -o /dev/null -w '%{http_code}' "$base$1"; }
expect "/api/map/style.json without a session" "$(status /api/map/style.json)" 401
expect "unknown path" "$(status /missing)" 404

if [ "$failed" -ne 0 ]; then
  docker logs "$container" >&2 || true
  echo "image-test: FAILED" >&2
  exit 1
fi
echo "image-test: all checks passed"
