# Provisioning

## `setup.sh`
Idempotent provisioner for a fresh Ubuntu 24.04 VM. Installs Docker Engine + all
tooling, builds the lab images, seeds the host-proof marker.

```bash
chmod +x setup.sh
./setup.sh              # full provision (uses sudo)
newgrp docker           # apply the docker group without logout
./setup.sh              # re-run to build images now that docker works
./setup.sh --status     # show what's installed
```

Take a VMware snapshot **`lab-ready`** afterwards.

## Daemon configs

### `daemon-hardened.json` → defensive re-run
Copy to `/etc/docker/daemon.json`, then `sudo systemctl restart docker`.
- `icc:false` — no inter-container comms by default
- `no-new-privileges:true` — daemon-wide
- `userns-remap:default` — **root-in-container ≠ root-on-host** (the big one)
- `live-restore`, `userland-proxy:false`, log rotation, ulimits

> ⚠️ Enabling `userns-remap` relocates image/container storage under a remapped
> UID range, so existing images must be re-pulled/rebuilt and some bind-mount
> permissions change. Do it on a snapshot and re-run `setup.sh` to rebuild.
>
> ⚠️ Docker Engine 29+ defaults to the **containerd image store**, which does
> **not** support `userns-remap`. This config therefore sets
> `"features":{"containerd-snapshotter":false}` to use the classic overlay2
> store. Confirm with `docker info | grep -i 'storage\|snapshotter'` after
> restart, and note the actual backend in the report.

### `daemon-insecure.json` → the "exposed API" scenario (host-level)
Models a daemon listening on **tcp://0.0.0.0:2375 with no TLS** — the real-world
misconfiguration behind the Shodan numbers (P3). For in-lab demos you normally
use the safer `api-exposed` socat sidecar in `vulnerable.yml`; use this only when
you want the genuine host-daemon version.

```bash
sudo cp daemon-insecure.json /etc/docker/daemon.json
# The systemd unit ALSO sets -H, which conflicts with "hosts" in daemon.json.
# Drop the unit's -H via an override:
sudo mkdir -p /etc/systemd/system/docker.service.d
printf '[Service]\nExecStart=\nExecStart=/usr/bin/dockerd\n' | \
  sudo tee /etc/systemd/system/docker.service.d/override.conf
sudo systemctl daemon-reload && sudo systemctl restart docker
ss -tlnp | grep 2375     # confirm it is listening
```

> 🔴 **Never** do this on a VM whose network is reachable by anything but the lab.
> Keep the VM on host-only/internal networking. Revert by deleting the override
> and restoring the default/ hardened daemon.json, then restart docker.
>
> ⚠️ Newer Docker Engine may **refuse to start** with a remote TCP listener and
> `"tls": false`. If so, the daemon will not come up — check
> `journalctl -u docker`. This is why the **socat sidecar** (`api-exposed` in
> `vulnerable.yml`) is the primary, reversible way to demo an exposed 2375 API
> in the lab; treat this host-daemon variant as optional and advanced.
