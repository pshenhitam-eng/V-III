#!/usr/bin/env bash
# Loop update IP DuckDNS setiap 5 menit (pengganti cron).
# Pemakaian:
#   DUCKDNS_DOMAIN=tomivier DUCKDNS_TOKEN=xxxx ./ddns-watch.sh

set -euo pipefail

: "${DUCKDNS_DOMAIN:?Set DUCKDNS_DOMAIN (subdomain tanpa .duckdns.org)}"
: "${DUCKDNS_TOKEN:?Set DUCKDNS_TOKEN dari https://www.duckdns.org}"

DIR="$(cd "$(dirname "$0")" && pwd)"

while true; do
  "$DIR/duckdns-update.sh" || echo "[$(date -Is)] update gagal, coba lagi nanti" >&2
  sleep 300
done
