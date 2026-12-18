#!/usr/bin/env bash
# teardown.sh — stop and clean the lab. Run inside the VM.
#   ./scripts/teardown.sh           # stop both stacks (keep volumes/images)
#   ./scripts/teardown.sh --purge   # also remove lab volumes, images, host markers
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PURGE=0; [ "${1:-}" = "--purge" ] && PURGE=1
cd "$ROOT/lab/compose"

VOL_FLAG=""; [ $PURGE = 1 ] && VOL_FLAG="-v"   # only remove named volumes on --purge
docker compose -f vulnerable.yml --profile attacker down $VOL_FLAG || true
docker compose -f hardened.yml down $VOL_FLAG || true
echo "[+] stacks stopped"

# Verify our lab containers are actually gone.
left=$(docker ps -a --filter 'name=dsl-' --filter 'name=dslh-' --format '{{.Names}}')
if [ -n "$left" ]; then echo "[!] still present: $left"; else echo "[+] no lab containers remain"; fi

if [ $PURGE = 1 ]; then
  docker image rm docker-sec-lab/vuln-web:latest docker-sec-lab/hardened-web:latest 2>/dev/null || true
  # Scoped to the exact marker prefix our PoCs create on the host /tmp.
  if ls /tmp/ESCAPED-* >/dev/null 2>&1; then sudo rm -f /tmp/ESCAPED-* && echo "[+] removed host escape markers"; fi
  echo "[+] purged lab images"
fi
