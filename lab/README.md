# Lab (lab-as-code)

The runtime definition of the lab. Everything here runs inside the Ubuntu 24.04
VM (VMware). See `PROJECT-BLUEPRINT.md` §5 and `provision/README.md`.

## Quickstart (inside the VM)
```bash
# 1. provision the host (Docker Engine + scanners + Falco + images)
lab/provision/setup.sh
newgrp docker && lab/provision/setup.sh    # build images once docker works

# 2. bring up the vulnerable target stack
cd lab/compose
docker compose -f vulnerable.yml up -d
docker compose -f vulnerable.yml --profile attacker up -d   # + Kali attacker

# 3. run the attack chain (from repo root)
../../scripts/run-chain.sh

# 4. harden and re-run
docker compose -f hardened.yml up -d
```

## Components
| Path | What it is |
|------|------------|
| `targets/vuln-app/` | the deliberately vulnerable Flask app (RCE + leaks) |
| `images/vuln/` | bad image: root, baked secrets, old CVE-heavy base |
| `images/hardened/` | good image: distroless, non-root, pinned, no secrets |
| `compose/vulnerable.yml` | target stack: web + privileged + capadmin + socket + exposed-API + (attacker) |
| `compose/hardened.yml` | same roles locked down (cap-drop, no-new-privs, read-only, socket-proxy) |
| `provision/` | `setup.sh`, hardened/insecure `daemon.json` variants |

## Service → attack-path map
| Service | Container | Demonstrates |
|---------|-----------|--------------|
| `web` | `dsl-web` | P1 leaked image + P2 RCE entry |
| `privileged-svc` | `dsl-privileged` | P2 path A (privileged escape) |
| `capadmin-svc` | `dsl-capadmin` | P2 path A' (CAP_SYS_ADMIN / cgroup) |
| `socket-svc` | `dsl-socket` | P3 path B (mounted docker.sock) |
| `api-exposed` | `dsl-api` | P3 path C (unauth TCP 2375) |
| `attacker` | `dsl-attacker` | Kali attacker box (profile `attacker`) |
