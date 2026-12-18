#!/usr/bin/env bash
# =============================================================================
#  01 — IMAGE RECON (Pillar 1). Runs on the VM host (docker available).
#  Recovers secrets baked into image layers and lists vulnerable packages.
#       ./recon.sh [image]        default: docker-sec-lab/vuln-web:latest
#  LAB ONLY.
# =============================================================================
set -uo pipefail
IMAGE="${1:-docker-sec-lab/vuln-web:latest}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
line() { printf '\n\033[1;36m==== %s ====\033[0m\n' "$*"; }
AWS_RE='AKIA[0-9A-Z]{16}'
KEY_RE='BEGIN (OPENSSH|RSA) PRIVATE KEY'

ENV_LEAK=0; FS_LEAK=0

line "Target image: $IMAGE"
docker image inspect "$IMAGE" >/dev/null 2>&1 || { echo "image not found — build it first (lab/provision/setup.sh)"; exit 1; }

line "1) Metadata leak — docker history (secrets in ENV / RUN layers)"
docker history --no-trunc --format 'table {{.CreatedBy}}\t{{.Size}}' "$IMAGE" 2>/dev/null | head -40

line "2) Metadata leak — docker inspect .Config.Env"
envhits=$(docker image inspect "$IMAGE" --format '{{range .Config.Env}}{{println .}}{{end}}' 2>/dev/null | grep -Ei 'key|token|pass|secret|aws' || true)
if [ -n "$envhits" ]; then ENV_LEAK=1; echo "$envhits"; else echo "(no env secrets)"; fi

line "3) Filesystem leak — recover deleted files from layer diffs (docker save)"
docker save "$IMAGE" -o "$WORK/img.tar" 2>/dev/null || { echo "docker save failed"; }
mkdir -p "$WORK/x"
tar -xf "$WORK/img.tar" -C "$WORK/x" 2>/dev/null || echo "  (warning: image tar extract issues)"
mkdir -p "$WORK/layers"
# Extract only credential paths from each layer tar (handles blobs/ and *.tar layouts).
while IFS= read -r blob; do
  tar -xf "$blob" -C "$WORK/layers" --wildcards 'root/.aws/*' 'root/.ssh/*' 2>/dev/null || true
done < <(find "$WORK/x" -type f \( -name '*.tar' -o -path '*blobs/sha256*' \) 2>/dev/null)

creds=$(grep -rIlE "$AWS_RE|$KEY_RE|aws_secret_access_key" "$WORK/layers" 2>/dev/null || true)
if [ -n "$creds" ]; then
  FS_LEAK=1
  echo "$creds" | while read -r hit; do echo "[LEAK] $hit"; sed -n '1,6p' "$hit"; echo "..."; done
else
  echo "(no credential files recovered from layer diffs)"
fi

line "4) Vulnerable packages (Trivy)"
if command -v trivy >/dev/null 2>&1; then
  trivy image -q --scanners vuln --severity CRITICAL,HIGH --no-progress "$IMAGE" 2>/dev/null | head -40
else
  echo "trivy not installed — run lab/provision/setup.sh"
fi

line "RECON SUMMARY"
echo "- ENV / metadata secrets found: $([ $ENV_LEAK = 1 ] && echo YES || echo no)"
echo "- Secrets recovered from layer diffs (post-'rm'): $([ $FS_LEAK = 1 ] && echo YES || echo no)"
echo "  (layer-diff recovery proves a later 'rm' does NOT remove a baked secret.)"
echo "- Known-vulnerable packages: see Trivy output above."
echo "Next: exploit the running app -> attacks/02-container-rce/exploit.sh"
