#!/usr/bin/env bash
# =============================================================================
#  setup.sh — provision the Docker Security lab on a fresh Ubuntu 24.04 host.
#  Idempotent: safe to re-run. Run as a normal user with sudo rights:
#       ./setup.sh            # full provision
#       ./setup.sh --status   # just print what's installed
#  Installs: Docker Engine (NOT Docker Desktop), Trivy, Grype, Syft, dive,
#  Docker Scout, docker-bench-security, Falco; builds the lab images; seeds a
#  host-proof marker. See PROJECT-BLUEPRINT.md §5.
# =============================================================================
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LAB_DIR="$REPO_ROOT/lab"
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
log()  { echo -e "${GREEN}[+]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }
err()  { echo -e "${RED}[x]${NC} $*" >&2; }
have() { command -v "$1" >/dev/null 2>&1; }

require_ubuntu() {
  if ! grep -qi ubuntu /etc/os-release 2>/dev/null; then
    warn "Not Ubuntu — script targets Ubuntu 24.04; continuing best-effort."
  fi
}

install_docker() {
  if have docker && docker version >/dev/null 2>&1; then
    log "Docker Engine already installed: $(docker --version)"; return
  fi
  log "Installing Docker Engine from the official repository..."
  sudo apt-get update -y
  sudo apt-get install -y ca-certificates curl gnupg
  sudo install -m 0755 -d /etc/apt/keyrings
  if [ ! -f /etc/apt/keyrings/docker.asc ]; then
    sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
    sudo chmod a+r /etc/apt/keyrings/docker.asc
  fi
  local arch codename
  arch="$(dpkg --print-architecture)"
  codename="$(. /etc/os-release && echo "${VERSION_CODENAME}")"
  echo "deb [arch=${arch} signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${codename} stable" \
    | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
  sudo apt-get update -y
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  sudo usermod -aG docker "$USER" || true
  sudo systemctl enable --now docker
  warn "Added $USER to the docker group — log out/in (or 'newgrp docker') for it to take effect."
}

install_scanners() {
  # Trivy (official apt repo)
  if ! have trivy; then
    log "Installing Trivy..."
    sudo apt-get install -y wget apt-transport-https gnupg
    wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | sudo gpg --dearmor --yes -o /usr/share/keyrings/trivy.gpg
    echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main" \
      | sudo tee /etc/apt/sources.list.d/trivy.list >/dev/null
    sudo apt-get update -y && sudo apt-get install -y trivy
  else log "Trivy present: $(trivy --version | head -1)"; fi

  # Grype + Syft (Anchore install scripts)
  if ! have grype; then
    log "Installing Grype..."
    curl -sSfL https://raw.githubusercontent.com/anchore/grype/main/install.sh | sudo sh -s -- -b /usr/local/bin
  else log "Grype present: $(grype version | awk '/Version:/{print $2}')"; fi
  if ! have syft; then
    log "Installing Syft (SBOM)..."
    curl -sSfL https://raw.githubusercontent.com/anchore/syft/main/install.sh | sudo sh -s -- -b /usr/local/bin
  else log "Syft present"; fi

  # dive (layer inspector)
  if ! have dive; then
    log "Installing dive..."
    local ver="0.12.0"
    curl -fsSL -o /tmp/dive.deb "https://github.com/wagoodman/dive/releases/download/v${ver}/dive_${ver}_linux_amd64.deb"
    sudo apt-get install -y /tmp/dive.deb && rm -f /tmp/dive.deb
  else log "dive present"; fi

  # Docker Scout (docker CLI plugin)
  if ! docker scout version >/dev/null 2>&1; then
    log "Installing Docker Scout CLI plugin..."
    curl -fsSL https://raw.githubusercontent.com/docker/scout-cli/main/install.sh | sudo sh -s -- || \
      warn "Docker Scout install failed (needs Docker login for full use) — continuing."
  else log "Docker Scout present"; fi
}

install_bench() {
  if [ ! -d /opt/docker-bench-security ]; then
    log "Cloning docker-bench-security (CIS benchmark)..."
    sudo git clone --depth 1 https://github.com/docker/docker-bench-security.git /opt/docker-bench-security
  else log "docker-bench-security present at /opt/docker-bench-security"; fi
}

install_falco() {
  if ! have falco; then
    log "Installing Falco (runtime detection)..."
    curl -fsSL https://falco.org/repo/falcosecurity-packages.asc | sudo gpg --dearmor --yes -o /usr/share/keyrings/falco-archive-keyring.gpg
    echo "deb [signed-by=/usr/share/keyrings/falco-archive-keyring.gpg] https://download.falco.org/packages/deb stable main" \
      | sudo tee /etc/apt/sources.list.d/falcosecurity.list >/dev/null
    sudo apt-get update -y
    # Non-interactive: use the modern eBPF driver (no kernel module build).
    echo "falco falco/driver_choice select Modern eBPF" | sudo debconf-set-selections || true
    echo "falco falco/unattended_driver boolean true"    | sudo debconf-set-selections || true
    sudo DEBIAN_FRONTEND=noninteractive FALCO_FRONTEND=noninteractive FALCO_DRIVER_CHOICE=modern_ebpf \
      apt-get install -y dialog falco || \
      warn "Falco apt install failed — fallback: run Falco as a container (see defense/detection/README.md)."
  else
    log "Falco present: $(falco --version 2>/dev/null | head -1)"
  fi
  # (Re)install our custom rules every run (idempotent) and validate them.
  if have falco && [ -f "$REPO_ROOT/defense/detection/falco-rules.yaml" ]; then
    sudo install -D -m 0644 "$REPO_ROOT/defense/detection/falco-rules.yaml" /etc/falco/rules.d/dsl-lab-rules.yaml
    # Validate WITH the base ruleset loaded (our rules reuse its macros:
    # spawned_process/container/open_read). Validating our file alone would
    # wrongly report "undefined macro".
    local base=/etc/falco/falco_rules.yaml
    if [ -f "$base" ] && sudo falco --validate "$base" --validate /etc/falco/rules.d/dsl-lab-rules.yaml >/dev/null 2>&1; then
      log "Falco custom rules validated (with base ruleset)."
    elif sudo falco --validate /etc/falco/rules.d/dsl-lab-rules.yaml >/dev/null 2>&1; then
      log "Falco custom rules validated."
    else
      warn "Falco rule validation inconclusive standalone — rules still load at runtime if the base ruleset defines the macros (verify: systemctl restart falco-modern-bpf && journalctl -u falco-modern-bpf | grep dsl)."
    fi
  fi
}

seed_host_marker() {
  # Check with the SAME privileges used to create it (an ordinary user cannot
  # stat /root, so a plain [ -f ] would be false every run and re-seed).
  if ! sudo test -f /root/HOST_PROOF.txt; then
    log "Seeding host-proof marker (/root/HOST_PROOF.txt)..."
    echo "DOCKER-SEC-LAB host proof — if an escape PoC can read this, it reached the host. $(date -u +%FT%TZ)" \
      | sudo tee /root/HOST_PROOF.txt >/dev/null
  else
    log "Host-proof marker already present."
  fi
}

IMAGES_OK=0
build_images() {
  if ! docker version >/dev/null 2>&1; then
    warn "Docker not usable yet (group change pending) — skipping image build. Re-run after 'newgrp docker'."; return
  fi
  log "Building lab images..."
  docker build -t docker-sec-lab/vuln-web:latest     -f "$LAB_DIR/images/vuln/Dockerfile"     "$LAB_DIR" || { err "vuln image build failed"; return; }
  docker build -t docker-sec-lab/hardened-web:latest -f "$LAB_DIR/images/hardened/Dockerfile" "$LAB_DIR" || { err "hardened image build failed"; return; }
  log "Pulling supporting images..."
  local ok=1
  for i in ubuntu:22.04 docker:27-cli alpine/socat:latest tecnativa/docker-socket-proxy:latest curlimages/curl:latest; do
    docker pull "$i" >/dev/null 2>&1 || { warn "pull failed: $i"; ok=0; }
  done
  # Verify the two built images actually exist before declaring readiness.
  if docker image inspect docker-sec-lab/vuln-web:latest docker-sec-lab/hardened-web:latest >/dev/null 2>&1; then
    IMAGES_OK=$ok
  fi
}

status() {
  echo "==== Lab tool status ===="
  for t in docker trivy grype syft dive falco git; do
    if have "$t"; then printf "  %-8s OK\n" "$t"; else printf "  %-8s MISSING\n" "$t"; fi
  done
  docker scout version >/dev/null 2>&1 && echo "  scout    OK" || echo "  scout    MISSING"
  [ -d /opt/docker-bench-security ] && echo "  bench    OK" || echo "  bench    MISSING"
  for img in docker-sec-lab/vuln-web:latest docker-sec-lab/hardened-web:latest; do
    docker image inspect "$img" >/dev/null 2>&1 && printf "  img  %-28s OK\n" "$img" || printf "  img  %-28s MISSING\n" "$img"
  done
  sudo test -f /root/HOST_PROOF.txt && echo "  marker   OK" || echo "  marker   MISSING"
  echo "========================="
}

main() {
  if [ "${1:-}" = "--status" ]; then status; exit 0; fi
  require_ubuntu
  install_docker
  install_scanners
  install_bench
  install_falco
  seed_host_marker
  build_images
  status
  if [ "$IMAGES_OK" = 1 ]; then
    log "Provision complete. Next: cd lab/compose && docker compose -f vulnerable.yml up -d"
    warn "Take a VMware snapshot named 'lab-ready' now."
  else
    warn "NOT READY: images were not all built/pulled (docker group pending, or a build/pull failed)."
    warn "Run 'newgrp docker' then re-run ./setup.sh, and confirm with ./setup.sh --status before snapshotting."
  fi
}
main "$@"
