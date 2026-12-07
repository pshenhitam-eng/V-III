#!/usr/bin/env bash
# Jalankan server web + updater DuckDNS sekaligus.
# Isi .env dulu (lihat .env.example), lalu: ./start.sh

set -euo pipefail
cd "$(dirname "$0")"

if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi

PORT="${PORT:-80}"
PIDS=()

cleanup() {
  for pid in "${PIDS[@]:-}"; do
    kill "$pid" 2>/dev/null || true
  done
}
trap cleanup EXIT INT TERM

python3 -m http.server "$PORT" --directory . &
PIDS+=($!)
echo "Web server: http://0.0.0.0:${PORT}"

if [ -n "${DUCKDNS_DOMAIN:-}" ] && [ -n "${DUCKDNS_TOKEN:-}" ]; then
  ./ddns-watch.sh &
  PIDS+=($!)
  echo "DuckDNS: ${DUCKDNS_DOMAIN}.duckdns.org -> IP publik server"
else
  echo "DuckDNS belum aktif: isi DUCKDNS_DOMAIN dan DUCKDNS_TOKEN di .env"
fi

wait
