#!/usr/bin/env bash
# Uji cepat: syntax check semua script shell yang dilacak git.
set -euo pipefail

cd "$(dirname "$0")"

count=0
while IFS= read -r f; do
  [ -f "$f" ] || continue
  first="$(head -n 1 "$f")"
  case "$first" in
    *bash*|*"/sh"*) ;;
    *) continue ;;
  esac
  bash -n "$f"
  echo "ok: $f"
  count=$((count + 1))
done < <(git ls-files)

echo "Total: $count script"
