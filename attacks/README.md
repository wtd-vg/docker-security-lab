# Attack chain runbook (LAB ONLY)

The single end-to-end kill chain that stitches the three pillars together. Run
**only** inside the isolated lab VM against `lab/compose/vulnerable.yml`. Every
step writes proof to `evidence/` (timestamped) via `scripts/run-chain.sh`.

```
 P1 Images            P2 Privileges                    P3 Sockets/API
 ─────────            ─────────────                    ──────────────
 01 recon    ──►  02 rce  ──►  03a enumerate  ──►  03b/03c/04 escape  ──►  host root
 leaked secret   command      capsh, socket?,     A) privileged mount
 + vuln pkg      injection    privileged?, API?   B) docker.sock
                 → root in                        C) tcp://…:2375
                 container
```

## Steps

| # | Script | Where it runs | Proves |
|---|--------|---------------|--------|
| 01 | `01-image-recon/recon.sh` | VM host | secret recoverable from image layers + CVEs in packages |
| 02 | `02-container-rce/exploit.sh <url>` | attacker → `web` | command injection → RCE as root in the container |
| 03a | `03-privilege-escape/enumerate.sh` | inside a container | which escape path is available (caps/socket/API) |
| 03b | `03-privilege-escape/escape-privileged.sh` | inside `privileged-svc` | path A: mount host disk → read host files |
| 03b' | `03-privilege-escape/escape-cap-sys-admin.sh` | inside `capadmin-svc` | path A' (cgroup) + why cgroup v2 changes it |
| 04b | `04-socket-pivot/escape-docker-sock.sh` | inside `socket-svc` | path B: socket → `run -v /:/host` → host root |
| 04c | `04-socket-pivot/escape-tcp-2375.sh <host>` | attacker | path C: unauth Docker API → host root |

## The primary single-chain demo (for the talk)
1. `recon.sh` — pull the leaked AWS key + a vulnerable package out of the image.
2. `exploit.sh http://web:8080` — command injection → `id` returns **root**.
3. Through that RCE, run the `enumerate.sh` checks — discover `api-exposed:2375`
   reachable on the lab network.
4. `escape-tcp-2375.sh api-exposed` — create a container via the API that mounts
   `/` and read `/root/HOST_PROOF.txt` → **host compromised**.
5. Re-run the whole thing against `hardened.yml` → every escape step fails and
   Falco fires (see `defense/`).

## Proof convention
Escapes are **non-destructive by default**: they *read* `/root/HOST_PROOF.txt`
(seeded by `setup.sh`) to prove host reach. Pass `--write` to drop a marker file
on the host instead. Nothing is damaged, no real credentials are used.

## Safety
Isolated VM, host-only networking, snapshot before each run. These scripts target
the local lab only. Do not point them at anything you do not own.
