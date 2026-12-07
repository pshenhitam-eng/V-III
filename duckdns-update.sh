#!/usr/bin/env bash
# Update IP untuk subdomain DuckDNS (gratis).
# Pemakaian:
#   DUCKDNS_DOMAIN=tomivier DUCKDNS_TOKEN=xxxx ./duckdns-update.sh
# Opsional: kirim IP manual sebagai argumen pertama.

set -euo pipefail

: "${DUCKDNS_DOMAIN:?Set DUCKDNS_DOMAIN (subdomain tanpa .duckdns.org)}"
: "${DUCKDNS_TOKEN:?Set DUCKDNS_TOKEN dari https://www.duckdns.org}"

IP="${1:-}"
if [ -z "$IP" ]; then
  IP="$(curl -fsS https://api.ipify.org)"
fi

RESPONSE="$(curl -fsS "https://www.duckdns.org/update?domains=${DUCKDNS_DOMAIN}&token=${DUCKDNS_TOKEN}&ip=${IP}")"
echo "DuckDNS [${DUCKDNS_DOMAIN}.duckdns.org -> ${IP}]: ${RESPONSE}"
