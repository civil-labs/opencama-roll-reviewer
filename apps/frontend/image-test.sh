#!/bin/sh
# Checks how a Roll Reviewer frontend image serves pages and assets:
#
#   sh apps/frontend/image-test.sh IMAGE
#
# Adapted from opencama-record-keeper's scripts/image-test.sh. It runs IMAGE on a
# random local port, and removes the container afterwards. The /api proxy isn't
# checked, since it needs a backend. Exits 0 if all pass, 1 if any failed, 2 on a
# usage error. Needs only docker and curl.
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

container=$(docker run -d -p 127.0.0.1::80 "$image")
port=$(docker port "$container" 80/tcp | head -n 1 | sed 's/.*://')
base="http://127.0.0.1:$port"

i=0
until curl -fs -o /dev/null "$base/"; do
  i=$((i + 1))
  if [ "$i" -ge 30 ]; then
    echo "FAIL: no answer from $base/ after 30 s" >&2
    docker logs "$container" >&2 || true
    exit 1
  fi
  sleep 1
done

failed=0
pass() { echo "ok   $1"; }
fail() { echo "FAIL $1"; failed=1; }
# header PATH NAME: every value of one response header, without the CRs.
header() {
  curl -s -o /dev/null -D - "$base$1" |
    awk -v n="$2" '{ sub(/\r$/, "") }
      tolower($0) ~ "^" tolower(n) ":" { sub(/^[^:]*: */, ""); print }'
}
status() { curl -s -o /dev/null -w '%{http_code}' "$base$1"; }
# expect DESCRIPTION ACTUAL WANTED
expect() {
  if [ "$2" = "$3" ]; then pass "$1"; else fail "$1: got '$2', want '$3'"; fi
}

docker exec "$container" cat /usr/share/nginx/html/index.html > "$work/index.html"

# The app, and the fallback for the app's own routes.
for path in / /admin; do
  expect "$path status" "$(status "$path")" 200
  expect "$path Content-Type" "$(header "$path" Content-Type)" text/html
  curl -s "$base$path" > "$work/body"
  if cmp -s "$work/body" "$work/index.html"; then
    pass "$path is index.html"
  else
    fail "$path is not index.html"
  fi
done

# Every asset is served and cached, and module scripts have a JavaScript type.
assets=$(docker exec "$container" find /usr/share/nginx/html/assets -type f |
  sed 's|^/usr/share/nginx/html||')
[ -n "$assets" ] || fail "no files in assets/"
worker=0
for path in $assets; do
  expect "$path status" "$(status "$path")" 200
  case $(header "$path" Cache-Control) in
    *immutable*) pass "$path is cached" ;;
    *) fail "$path has no immutable Cache-Control" ;;
  esac
  case $path in
    *.js | *.mjs)
      expect "$path Content-Type" "$(header "$path" Content-Type)" application/javascript
      ;;
    *.css)
      expect "$path Content-Type" "$(header "$path" Content-Type)" text/css
      ;;
  esac
  case $path in *maplibre-gl-worker*) worker=1 ;; esac
done
[ "$worker" -eq 1 ] || fail "MapLibre's worker isn't in assets/"

# A missing asset is a 404, not the app.
expect "/assets/missing.js status" "$(status /assets/missing.js)" 404

if [ "$failed" -ne 0 ]; then
  echo "image-test: FAILED" >&2
  exit 1
fi
echo "image-test: all checks passed"
