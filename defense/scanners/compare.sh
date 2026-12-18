#!/usr/bin/env bash
# =============================================================================
#  6A — SCANNER COMPARISON. Runs Trivy, Grype, Docker Scout and Syft over an
#  identical image set, records tool versions + image digests + per-scan exit
#  codes (so missing/failed scans are not mistaken for "0 vulnerabilities").
#       ./compare.sh                 # default image gradient
#       ./compare.sh img1 img2 ...   # custom set
#  Then: python3 -I parse_results.py
# =============================================================================
set -uo pipefail
OUT="$(dirname "$0")/results"; mkdir -p "$OUT"
IMAGES=("$@")
if [ ${#IMAGES[@]} -eq 0 ]; then
  IMAGES=(
    docker-sec-lab/vuln-web:latest
    docker-sec-lab/hardened-web:latest
    python:3.9-bullseye
    python:3.11-slim-bookworm
    gcr.io/distroless/python3-debian12:nonroot
  )
fi
safe(){ echo "$1" | tr '/:' '__'; }

# ---- manifest: reproducibility metadata ----
MAN="$OUT/manifest.txt"; : > "$MAN"
{
  echo "run_utc=$(date -u +%FT%TZ)"
  echo "platform=$(uname -s)/$(uname -m)"
  echo "trivy=$(trivy --version 2>/dev/null | head -1)"
  echo "grype=$(grype version 2>/dev/null | awk '/Version:/{print $2}')"
  echo "scout=$(docker scout version 2>/dev/null | head -1)"
  echo "syft=$(syft version 2>/dev/null | awk '/Version:/{print $2}')"
} >> "$MAN"

runscan(){ # runscan <scanner> <img> <safe> <cmd...>
  local sc="$1" img="$2" s="$3"; shift 3
  rm -f "$OUT/$sc-$s".* 2>/dev/null
  "$@"; echo $? > "$OUT/$sc-$s.rc"
}

for img in "${IMAGES[@]}"; do
  s=$(safe "$img")
  echo "=== $img ==="
  if ! docker image inspect "$img" >/dev/null 2>&1; then
    echo "  pulling..."; docker pull "$img" >/dev/null 2>&1 || { echo "  SKIP (pull failed)"; continue; }
  fi
  # record identity (digest/id) so results are reproducible
  {
    echo "image=$img"
    echo "  id=$(docker image inspect "$img" --format '{{.Id}}' 2>/dev/null)"
    echo "  digest=$(docker image inspect "$img" --format '{{join .RepoDigests ","}}' 2>/dev/null)"
  } >> "$MAN"

  command -v trivy >/dev/null 2>&1 && { echo "  [trivy]"; runscan trivy "$img" "$s" trivy image -q -f json -o "$OUT/trivy-$s.json" --scanners vuln "$img"; }
  command -v grype >/dev/null 2>&1 && { echo "  [grype]"; runscan grype "$img" "$s" sh -c "grype '$img' -o json > '$OUT/grype-$s.json' 2>/dev/null"; }
  docker scout version >/dev/null 2>&1 && { echo "  [scout]"; runscan scout "$img" "$s" docker scout cves --format sarif --output "$OUT/scout-$s.sarif" "$img"; }
  command -v syft  >/dev/null 2>&1 && { echo "  [syft]";  runscan syft  "$img" "$s" sh -c "syft '$img' -o json > '$OUT/syft-$s.json' 2>/dev/null"; }
done
echo
echo "Raw results + manifest.txt in $OUT. Build the table with:"
echo "  python3 -I $(dirname "$0")/parse_results.py"
