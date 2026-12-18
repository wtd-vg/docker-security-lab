# Images — the Pillar 1 contrast

Two images run the **same app** on purpose, so the only variable is image hygiene.

| | `vuln/` | `hardened/` |
|---|---------|-------------|
| Base | `python:3.9-bullseye` (fat, old) | distroless `python3-debian12:nonroot` (multi-stage) |
| User | root (no `USER`) | non-root (uid 65532) |
| Secrets | AWS key + SSH key baked into a layer, ENV tokens | none |
| Deps | old, CVE-bearing pins | current, patched pins |
| Shell | `/bin/sh`, coreutils present → RCE has tools | **no shell / no package manager** → command injection has nothing to run |
| Pinning | mutable tag | tag now, digest-pin + cosign in prod |
| Healthcheck | none | yes |

## Build (context is `lab/`)
```bash
docker build -t docker-sec-lab/vuln-web:latest     -f images/vuln/Dockerfile     .
docker build -t docker-sec-lab/hardened-web:latest -f images/hardened/Dockerfile .
```

## Teaching points
- **Deleting a secret in a later layer does not remove it** — `docker history` /
  `dive` / `docker save` recover it from the earlier layer's diff. (See
  `attacks/01-image-recon/recon.sh`.)
- A minimal base shrinks both the **CVE surface** (experiment 6A) and the
  **post-exploitation surface**: no shell means the command-injection RCE in the
  same app cannot spawn a process on the hardened image.
- Image hardening ≠ app security — the app is still vulnerable; this is why
  defense-in-depth (runtime + config) matters.
