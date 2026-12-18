# Hardening & re-test

Turns each attack-chain link off and proves it with measurements (decision 7A).

## 1. CIS Docker Benchmark (objective score)
```bash
cd /opt/docker-bench-security
sudo ./docker-bench-security.sh | tee ~/bench-before.txt     # on the vulnerable host
# ...apply hardening (below)...
sudo ./docker-bench-security.sh | tee ~/bench-after.txt
diff <(grep -E '^\[(WARN|PASS|INFO)\]' ~/bench-before.txt) \
     <(grep -E '^\[(WARN|PASS|INFO)\]' ~/bench-after.txt)
```
Report the WARN→PASS delta and map the key WARNs to our findings.

## 2. The controls (defense-in-depth)
| Layer | Control | Where |
|-------|---------|-------|
| Image | distroless/slim, non-root USER, no build secrets, pin by digest, sign+verify (cosign) | `lab/images/hardened/Dockerfile` |
| Container | `cap_drop: ALL` + minimal add, `no-new-privileges`, read-only rootfs + tmpfs, pids-limit | `lab/compose/hardened.yml` |
| Kernel/MAC | seccomp default (never `unconfined`), AppArmor `docker-default`, user-namespace remap | `provision/daemon-hardened.json` |
| Socket/API | never bind-mount the socket into app containers; filtering **socket-proxy** (allow-list, isolated network) — *implemented*. mTLS-on-2376 and rootless Docker are recommended next steps, **not** in this compose | `lab/compose/hardened.yml` |
| Daemon | `icc:false`, `userland-proxy:false`, `live-restore`, rootless Docker | `provision/daemon-hardened.json` |

## 3. Experiment 6B — config-flag matrix
```bash
./escape-matrix.sh        # prints the truth table, writes matrix.md
```
Run it once with the default daemon and once with `userns-remap` enabled to show
the effect of each control on the same escape.

## 4. Custom seccomp (going beyond the default)
Start from Docker's default profile and remove syscalls the workload never needs
(e.g. `mount`, `unshare`, `keyctl`, `ptrace`):
```bash
curl -fsSL -o seccomp-tight.json \
  https://raw.githubusercontent.com/moby/moby/master/profiles/seccomp/default.json
# edit: drop unneeded syscalls, then:
docker run --security-opt seccomp="$PWD/seccomp-tight.json" ...
```
Verify a blocked syscall now fails inside the container (e.g. `unshare -Urm` → EPERM).

## 5. Re-run the chain (the proof)
```bash
docker compose -f ../../lab/compose/hardened.yml up -d
# run each attacks/ step again and record:
```
| Chain step | Vulnerable | Hardened | Why it breaks |
|------------|:----------:|:--------:|---------------|
| 01 image recon (secret) | leaks | no secret | distroless, no baked creds |
| 02 RCE (command injection) | root RCE | no shell to exec | distroless has no `/bin/sh` |
| 03b privileged mount | host root | blocked | no privileged, cap-drop, seccomp |
| 04b docker.sock | host root | n/a | socket not mounted (proxy only) |
| 04c tcp 2375 | host root | n/a | API not exposed; mTLS/rootless |

Capture both runs to `evidence/` and put the filled tables in report §11.
