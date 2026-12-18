# Building the lab VM (fully automated, no WSL)

This machine has **WSL2 disabled** (Virtual Machine Platform off — which is what
lets VMware run at full speed). So instead of rebuilding the live-server ISO for
autoinstall, we use the **Ubuntu cloud image + cloud-init**, which needs no
installer and no ISO repack — only a tiny NoCloud *seed* ISO we build with pure
Python (`pycdlib`).

## Pieces
| File | Role |
|------|------|
| `user-data` | cloud-init config: creates `lab` user (pw `lab` + injected SSH key), installs open-vm-tools/git/curl, grows rootfs. `__SSHKEY__` is filled at build time. |
| `meta-data` | instance id + hostname |
| `make-seed.py` | builds `seed.iso` (volume label `CIDATA`) from the two files — no mkisofs/WSL |

## Flow (what the build does)
1. Download the Ubuntu 24.04 cloud **OVA** (`E:\VMlab\cloudimg`) and verify SHA256.
2. Generate an SSH keypair (`E:\VMlab\keys`), render `user-data`, build `seed.iso`.
3. `ovftool` import the OVA → `E:\VMlab\docker-sec-lab\`.
4. Enlarge the virtual disk (`vmware-vdiskmanager -x 40GB`); cloud-init grows the
   rootfs to match on first boot.
5. Edit the `.vmx`: 4 GB RAM, 2 vCPU, **NAT** networking, attach `seed.iso` as CD.
6. `vmrun start ... nogui`; cloud-init configures the VM (~1–2 min).
7. `vmrun getGuestIPAddress -wait`; from the host, `scp` the repo in and run
   `lab/provision/setup.sh` over SSH (Docker Engine + scanners + Falco + images).
8. VMware snapshot **`lab-ready`**.

## Networking choice
**NAT**, on purpose: the VM needs outbound internet to install Docker/scanners/
Falco and pull base images. NAT gives that **without exposing the VM inbound to
the LAN**. All attack traffic stays inside the VM's own Docker networks, and the
web port is published only on the VM's `127.0.0.1`. For an air-gapped demo,
pre-pull every image, take a snapshot, then switch the adapter to host-only.

## Credentials (lab only)
`lab` / `lab`, passwordless sudo. SSH key at `E:\VMlab\keys\lab_ed25519`
(automation only; not committed). Throwaway VM — never reuse these anywhere.

## Re-running
`make-seed.py` and the OVA import are idempotent enough to redo on a fresh VM
folder. Delete `E:\VMlab\docker-sec-lab\` to start over.
