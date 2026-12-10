#!/usr/bin/env bash
# Validate every nginx config in this repo with `nginx -t`, inside Docker.
# Nothing to install except Docker.
#
#   ./scripts/test-configs.sh                     # lab config + all examples
#   ./scripts/test-configs.sh examples/06-*.conf  # specific files
#
# Each example is tested ALONE, dropped into conf.d next to the repo's nginx.conf
# and snippets. Fake hostnames (app, api, ...) are mapped with --add-host, because
# nginx refuses to start if an upstream host doesn't resolve.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE="${NGINX_IMAGE:-nginx:1.27-alpine}"
HOSTS=(app app1 app2 app3 app4 api ws auth db1 db2 marvel dc)

ADD_HOSTS=()
for h in "${HOSTS[@]}"; do ADD_HOSTS+=(--add-host "$h:127.0.0.1"); done

# Throwaway self-signed cert for the HTTPS example
CERTS="$(mktemp -d)"
trap 'rm -rf "$CERTS"' EXIT
openssl req -x509 -nodes -newkey rsa:2048 -days 1 -subj "/CN=test" \
  -keyout "$CERTS/privkey.pem" -out "$CERTS/fullchain.pem" 2>/dev/null
chmod 644 "$CERTS"/*.pem

check() {   # $1 = label, $2 = directory to mount as conf.d
  if out=$(docker run --rm "${ADD_HOSTS[@]}" \
        -v "$ROOT/nginx/nginx.conf:/etc/nginx/nginx.conf:ro" \
        -v "$ROOT/nginx/snippets:/etc/nginx/snippets:ro" \
        -v "$CERTS:/etc/nginx/certs:ro" \
        -v "$2:/etc/nginx/conf.d:ro" \
        --entrypoint nginx "$IMAGE" -t 2>&1); then
    printf '  \033[32mPASS\033[0m  %s\n' "$1"
  else
    printf '  \033[31mFAIL\033[0m  %s\n%s\n' "$1" "$(sed 's/^/        /' <<<"$out")"
    FAILED=1
  fi
}

FAILED=0
echo "Testing with $IMAGE"

if [ $# -eq 0 ]; then
  check "nginx/conf.d (the lab)" "$ROOT/nginx/conf.d"
  set -- "$ROOT"/examples/*.conf
fi

for f in "$@"; do
  tmp="$(mktemp -d)"
  cp "$f" "$tmp/"
  check "$(basename "$f")" "$tmp"
  rm -rf "$tmp"
done

exit $FAILED
