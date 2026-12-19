# Docker Security Testing — Images, Container Privileges & Exposed Sockets
## Project Blueprint (comprehensive direction)

> **Course:** Penetration Testing (USTH, 3rd year) · **Team size:** 5 · **Deliverables:** technical report + presentation (all English).
> **Status of this file:** living master plan. Everything else in the repo hangs off this. Edit here first when direction changes.

---

## 0. Locked decisions (from kickoff)

| # | Decision | Choice |
|---|----------|--------|
| Topic | — | Docker Security Testing: Images, Container Privileges and Exposed Sockets |
| Language | — | **English** (report + slides + all deliverables) |
| Report | depth | No page limit; depth, analysis and insight prioritised over length |
| Structure (5) | A | Three pillars treated evenly, **stitched together by one end-to-end attack chain** |
| Insight (6) | A+B+C+D | (A) scanner comparison, (B) escape config-flag matrix, (C) Falco detection coverage, (D) web performance |
| Defense (7) | A | Attack → harden → **re-run the same chain** and measure before/after |
| Environment (8) | VMware | Ubuntu 24.04 Server VM on VMware Workstation 17.5.2, native Docker Engine, exported as a shareable appliance; VM data on drive E: |
| Collaboration (11) | A | Claude coordinates and **builds** (lab, PoC, hardening, report); Codex **reviews**; agy **researches current CVEs with citations + builds slides** |

**Scope / rules of engagement (hard rules):**
- All offensive activity happens **inside the isolated lab VM only**. No attacks against any third party, cloud account, or shared network.
- Internet data (e.g. count of exposed Docker APIs) is collected **passively** from Shodan/Censys **public statistics only** — no scanning, no connecting to third-party hosts.
- Lab network is **host-only / internal**; snapshots before every destructive step; no real credentials ever used.

---

## 1. Thesis / narrative

Containers are not a security boundary by default — they are a *default-permissive* packaging and isolation mechanism built from Linux primitives (namespaces, cgroups, capabilities) with security controls (seccomp, LSM, user namespaces) layered on top and frequently **weakened by operators** for convenience. This project demonstrates, in a reproducible lab, how three common weaknesses — **vulnerable/leaky images, over-privileged containers, and exposed Docker sockets/APIs** — chain into full host compromise, then shows how each link is **detected and broken** by configuration hardening and runtime monitoring, measured before vs. after.

Four experiments address these questions.
- **(A)** How much do image scanners *disagree*? (Trivy vs Grype vs Docker Scout on identical images.)
- **(B)** Which single configuration flags actually stop a container escape? (A controlled matrix toggling `--privileged`, capabilities, seccomp, AppArmor, user-namespaces.)
- **(C)** How much of the kill chain does runtime detection (Falco) actually catch? (Per-step caught/missed coverage.)
- **(D)** How do the two web profiles compare on readiness, latency, resource use and basic functionality?

---

## 2. Background depth (the knowledge spine for the report §3)

The report must *explain the mechanism before attacking it*. Minimum depth to cover:

- **Namespaces** — `pid`, `mnt`, `net`, `ipc`, `uts`, `user`, `cgroup`, `time`. What each isolates and what it does **not** (kernel is shared → kernel exploit = escape).
- **Cgroups v2** — resource limits; the historical `release_agent` escape (cgroup v1) and why v2 + the default setup changes it.
- **Capabilities** — the 40+ Linux capabilities; the Docker **default-granted set** vs `--privileged` (all caps + all devices + no seccomp/AppArmor confinement). Deep-dive the dangerous ones: `CAP_SYS_ADMIN`, `CAP_SYS_PTRACE`, `CAP_DAC_READ_SEARCH` (shocker-style host file read), `CAP_SYS_MODULE`, `CAP_NET_RAW`, `CAP_SYS_BOOT`.
- **Seccomp** — the Docker default profile (~40 syscalls blocked); what `--privileged` / `--security-opt seccomp=unconfined` removes.
- **LSM / AppArmor (& SELinux)** — the `docker-default` profile; `no-new-privileges`.
- **User namespaces** — root-in-container ≠ root-on-host when `userns-remap` is on; why it's off by default and why that matters.
- **Image model** — layers, union filesystem, image history, `ARG`/`ENV`/build-secret leakage, base-image CVE inheritance, tag mutability vs digest pinning, SBOM, provenance/attestation, signing (DCT/Notation, cosign/Sigstore).
- **Docker architecture** — client ↔ `dockerd` ↔ `containerd` ↔ `runc`; the Unix socket `/var/run/docker.sock`; TCP API `2375` (plain) vs `2376` (TLS); why socket access ≡ root on host.

---

## 3. The three pillars × four layers

Every pillar is treated through the **same four layers** so the report is symmetric and complete:

| Pillar | (1) Mechanism | (2) Attack | (3) Detection | (4) Remediation |
|--------|---------------|-----------|---------------|-----------------|
| **P1 — Images** | layers, history, secrets, base CVEs, supply chain | leaked secret in a layer; vulnerable package → RCE; typosquat/poisoned base; unpinned tag | scanners (Trivy/Grype/Scout), SBOM diff, registry events | distroless/minimal, non-root `USER`, digest pinning, multi-stage, no build secrets, sign + verify, scan in CI |
| **P2 — Privileges** | namespaces, cgroups, capabilities, seccomp, LSM, userns | `--privileged` / `CAP_SYS_ADMIN` → host mount / cgroup / core_pattern escape; `--pid=host`; host-path mounts | Falco rules, auditd, `docker inspect` drift | drop all caps + add minimal, `no-new-privileges`, seccomp/AppArmor on, `userns-remap`, read-only rootfs, rootless Docker |
| **P3 — Sockets/API** | `docker.sock`, containerd sock, TCP 2375/2376, DinD | mounted socket → `docker run -v /:/host` = host root; unauthenticated TCP 2375 pivot; API via Docker Desktop bug | Falco socket-access rules, API audit logs, netstat/exposure checks | never mount the socket; socket-proxy (allow-list API); TLS + mTLS on 2376; never expose 2375; rootless |

---

## 4. The end-to-end attack chain (the spine) — stitches the pillars together

A single coherent kill chain runs through all three pillars, demonstrated against the lab target stack:

```
[P1 Images]            [P2 Privileges]                 [P3 Sockets/API]
   │                        │                                │
 1. Recon image  ──►  2. Initial access  ──►  3. In-container recon  ──►  4. Escape  ──►  5. Host pivot
   history/dive:       exploit vuln web       capsh --print; is          choose live      root on host:
   leaked secret +     app (RCE) OR use       docker.sock mounted?       path (A/B/C)     read all secrets,
   vulnerable pkg      leaked creds → shell   privileged? caps? API?     ─────────────    drive Docker API,
                                                                          A) privileged   spawn privileged
                                                                             → mount /    containers,
                                                                          B) docker.sock  persistence
                                                                             → run -v /:/h
                                                                          C) TCP 2375
                                                                             → remote same
```

**Stage detail**
1. **Image recon (P1):** pull target image; `docker history --no-trunc`, `dive`, scanners → find an embedded secret (e.g. an API key/SSH key baked into a layer) and a known-vulnerable package.
2. **Initial access (P2 entry):** trigger RCE in the deliberately vulnerable app running in the container, *or* reuse the leaked credential → shell as the app user inside the container.
3. **In-container recon:** enumerate privilege context — am I root in the container? `capsh --print`, `/proc/1/status` caps, is `/var/run/docker.sock` present, is this `--privileged`, is a host path mounted, can I reach the Docker API on the network? (`deepce` automates this.)
4. **Escape — three parallel paths** (each a mini-demo, feeds experiment 6B):
   - **A. Over-privileged:** `--privileged`/`CAP_SYS_ADMIN` → mount the host block device or abuse `core_pattern`/cgroup `release_agent` → execute as root on host.
   - **B. Mounted socket:** `docker.sock` in the container → `docker -H unix://… run -v /:/host --privileged … chroot /host` → host root.
   - **C. Exposed API:** reach `tcp://host:2375` (unauthenticated) → same as B, remotely.
5. **Host pivot & impact:** as host root — read every container's secrets, control the Docker API, launch new privileged containers, establish persistence; demonstrate blast radius.
6. **Harden & re-run (§7 / defense):** apply the hardened configuration, run the *identical* chain, record which steps now fail and which detections fire.

---

## 5. Lab architecture (lab-as-code)

**Host runtime:** VMware Workstation 17.5.2 → Ubuntu Server 24.04.5 LTS VM (`docker-sec-lab`), native Docker Engine (NOT Docker Desktop), stored on **E:\VMlab**. Snapshots: `clean-install` → `lab-ready` → `pre-demo` → `hardened`. Exported as `.ovf` appliance for all 5 teammates.

**Inside the VM (all defined in `lab/`):**
- `compose/vulnerable.yml` — the deliberately-insecure target stack:
  - `web` — vulnerable app image (embedded secret + vulnerable dependency), runs as root.
  - `privileged-svc` — a container started with `--privileged` (and a variant with `CAP_SYS_ADMIN` only).
  - `socket-svc` — a container with `/var/run/docker.sock` bind-mounted.
  - Docker daemon variant exposing `tcp://0.0.0.0:2375` (toggled for the API demo).
- `compose/hardened.yml` — the same services, hardened (cap-drop, `no-new-privileges`, seccomp/AppArmor, read-only, userns, socket-proxy instead of raw socket, API over mTLS on 2376).
- `images/` — Dockerfiles: `vuln/` (the bad image) and `hardened/` (distroless, non-root, pinned, multi-stage) to contrast in P1.
- `attacker/` — Kali container on the same internal network (nmap, curl, exploit tooling, `deepce`, `CDK`).
- `provision/setup.sh` — idempotent: installs Docker Engine, scanners, Falco, docker-bench-security; builds images; sets `daemon.json`; prints lab status. Makes the VM reproducible without the appliance.

**Networks:** internal/host-only bridge; nothing bridged to the physical LAN.

---

## 6. Four lab experiments and optional context

- **6A — Scanner disagreement.** Run Trivy, Grype, Docker Scout (+ Syft for SBOM) on an identical set: a fat base (`node`/`python` full), a slim base, a distroless/hardened build, and one known-CVE image. Measure: total findings, CRITICAL/HIGH counts, unique-to-one-scanner findings, false-positive spot-checks, SBOM completeness. Output: a comparison table + a diverging-bar chart. **Insight:** scanners are not interchangeable; quantify the gap.
- **6B — Escape config-flag matrix.** For a fixed escape attempt (host-mount via `docker.sock` and via `--privileged`), toggle one control at a time — `--privileged` on/off, `--cap-drop=ALL` ± specific caps, `seccomp` default/unconfined, AppArmor on/off, `userns-remap` on/off, socket mounted/proxied — and record **escape succeeded / failed** for each cell. Output: a truth-table heatmap. **Insight:** shows the *minimum* control set that actually stops the escape.
- **6C — Falco detection coverage.** Instrument the lab with Falco; run the full attack chain; record per-step whether a rule fired (and which), the latency, and the noise. Output: a kill-chain-vs-detection coverage map. **Insight:** which links are observable and which are blind spots.
- **6D — Web performance trade-off (WS5).** Run `python3 -I defense/performance/benchmark.py` in the lab VM. Compare the web profiles over six alternating pairs, with 20 warm-up requests and 500 sequential requests per run. Report median paired changes and ranges for image size, readiness, mean and p95 latency, CPU, memory, request success and two smoke checks. Save the manifest, CSV and comparison under `evidence/6d-<UTC>/`. The comparison covers both image and runtime changes together.
- **6E — (optional, passive) Exposure in the wild.** Report public Shodan/Censys *statistics* for exposed Docker API (port 2375). Read-only, cited, no scanning. Frames real-world prevalence.

---

## 7. Defense & re-test (pillar 4 across the board)

- Map every finding to the **CIS Docker Benchmark** and run **docker-bench-security** before/after for an objective score delta.
- Apply defense-in-depth: minimal/non-root/signed images; `cap-drop ALL` + least-privilege add; `no-new-privileges`; seccomp + AppArmor enforced; `userns-remap`; read-only rootfs + `tmpfs`; never mount the socket (use a **socket-proxy** allow-list); API only via mTLS on 2376 or rootless; rootless Docker as the strong option.
- **Re-run the identical attack chain** on `hardened.yml`; produce a before/after table: each chain step → *worked / blocked / detected*.

---

## 8. Current threat landscape (report §12 — "tính cập nhật")

Anchor the project to real, recent events. **Claude drafts from knowledge up to ~2026; agy re-verifies every item against primary sources (NVD, vendor advisories) and supplies citations — items marked ⚠ must be confirmed before they go in the report.**

| CVE / event | What it is | Pillar |
|---|---|---|
| **CVE-2024-21626** | runc "Leaky Vessels" — fd/WORKDIR leak → container escape | P2 |
| CVE-2024-23651/23652/23653 | BuildKit "Leaky Vessels" companions (build-time escape) | P1/P2 |
| **CVE-2024-41110** | Docker Engine AuthZ-plugin bypass (API `Content-Length: 0`), regression of CVE-2018-15514 | P3 |
| **CVE-2024-3094** | `xz`/liblzma upstream backdoor — supply-chain in base images | P1 |
| ⚠ **CVE-2025-9074** | Docker Desktop — container reaching the Engine API without a socket mount → host access | P3 |
| ⚠ **CVE-2025-23266 "NVIDIAScape"** | NVIDIA Container Toolkit escape (hook/`LD_PRELOAD`) | P2 |
| ⚠ **runc advisories (Nov 2025)** | multiple runc escape fixes — confirm exact CVE IDs/versions | P2 |
| Shocker / CVE-2014-x (historical) | `CAP_DAC_READ_SEARCH` host file read — teaching baseline | P2 |

---

## 9. Deliverables

### 9.1 Report structure (`docs/report/`, one file per section)
1. Executive Summary
2. Introduction & Objectives
3. Background — Container Internals (the §2 depth)
4. Threat Model & Scope (attacker model, STRIDE view, rules of engagement)
5. Lab Architecture & Methodology (reproducible, lab-as-code)
6. Pillar 1 — Image Security (+ experiment 6A)
7. Pillar 2 — Container Privileges (+ experiment 6B)
8. Pillar 3 — Exposed Sockets & Docker API (+ 6E)
9. End-to-End Attack Chain (full walkthrough + evidence)
10. Detection Engineering (experiment 6C)
11. Hardening & Re-Test (CIS mapping, before/after, web performance 6D)
12. Current Threat Landscape (2024–2026, cited)
13. Findings Summary & Risk Ratings (CVSS, likelihood × impact)
14. Recommendations & Secure-by-Default Checklist
15. Conclusion & Future Work
16. Appendices — full PoC listings, scan outputs, Falco rules, exact reproduction steps, references

### 9.2 Presentation (`docs/presentation/`)
~20-minute talk, ~18–22 slides: hook (a recent incident) → why containers aren't a boundary → internals in one diagram → threat model → lab architecture → 3 pillars (1 concept + 1 demo each) → the live attack-chain demo → 4 experiment result slides (6A/6B/6C/6D) → hardening before/after → 2025–26 CVE landscape → takeaways + checklist → Q&A → references. Each member presents their own workstream. Live demo with a **recorded video backup**.

### 9.3 Evidence (`evidence/`)
Screenshots, terminal recordings (asciinema/gif), raw scan JSON, Falco logs, docker-bench reports — all timestamped and referenced by report section.

---

## 10. Work breakdown — 5 workstreams (one owner each; everyone presents their part)

| WS | Owner | Scope | Report sections |
|----|-------|-------|-----------------|
| **WS1 — Images** | TBD | image recon, secrets-in-layers, scanner comparison (6A), SBOM, signing, remediation | §6 |
| **WS2 — Privileges** | TBD | capabilities/`--privileged`/namespaces, escape PoCs, config-flag matrix (6B) | §7 |
| **WS3 — Sockets/API** | TBD | `docker.sock`, TCP 2375, socket-proxy, mTLS, passive OSINT (6E) | §8 |
| **WS4 — Detection & Hardening** | TBD | Falco (6C), seccomp/AppArmor/userns profiles, CIS/docker-bench, harden + re-run | §10, §11 |
| **WS5 — Lab & Integration** | TBD | web benchmark (6D), lab-as-code, snapshots, attack-chain orchestration (§9), report assembly + editing, presentation build, demo logistics | §5, §9, §11 (6D), editor |

> Assign names + strengths at the first team meeting. Suggested fit: strongest Linux/Docker person → WS2 or WS4; best writer/editor → WS5; best presenter can take any front-facing pillar.

---

## 11. Tooling

- **Lab:** VMware Workstation 17.5.2, Ubuntu 24.04.5, Docker Engine, `docker compose`.
- **Images/supply chain:** Trivy, Grype, Docker Scout, Syft (SBOM), `dive`, `docker history`, cosign/Sigstore, Notation/DCT.
- **Escape/enum:** `capsh`, `deepce`, `CDK`, manual mount/`core_pattern`/cgroup PoCs.
- **Sockets/API:** `curl` against the API, `docker -H`, `tecnativa/docker-socket-proxy`.
- **Detection:** Falco (+ rules), `auditd`, `docker events`.
- **Hardening/bench:** `docker-bench-security` (CIS), seccomp JSON profiles, AppArmor profiles, `userns-remap`, rootless Docker.
- **Attacker box:** Kali container (nmap, curl, metasploit optional).

## 12. AI collaboration model

- **Claude** — coordinates; builds the lab, PoC scripts, hardening configs, detection rules; drafts and assembles the report; verifies technical claims by running them in the lab.
- **Codex (astra 6.3, high)** — reviews: audits lab code, PoCs, compose/Dockerfiles and hardening for correctness, safety, and that PoCs prove what the report claims. Runs `codex exec review`.
- **agy (carbon, high)** — researches the 2024–2026 CVE/threat landscape with citations (resolves every ⚠), stress-tests the argument as a red-team reviewer, and builds the slide deck.

## 13. Milestones (pending the course deadline — TODO: fill exact dates)

| Phase | Output |
|-------|--------|
| M0 Kickoff | this blueprint; repo; roles assigned; lab VM downloading |
| M1 Lab up | VM provisioned, target stack running, snapshots taken |
| M2 Attacks | all three escape paths + full chain working, evidence captured |
| M3 Experiments | 6A/6B/6C/6D data collected, charts drawn |
| M4 Harden & re-run | hardened stack, before/after + CIS deltas |
| M5 Report draft | all sections drafted; Codex review; agy citations resolved |
| M6 Review & slides | report finalised; deck built; demo rehearsed + recorded |
| M7 Submit & present | final report + live demo |

---
*This blueprint is the single source of truth. Keep it current.*
