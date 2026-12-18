# Detection engineering — Falco (experiment 6C)

Measure how much of the kill chain runtime detection actually catches.

## Run Falco

**Option A — installed via `setup.sh` (modern eBPF):**
```bash
sudo cp falco-rules.yaml /etc/falco/rules.d/dsl-lab-rules.yaml
sudo systemctl restart falco
sudo journalctl -u falco -f | tee ../../evidence/falco-$(date +%F).log
```

**Option B — as a container (no host install):**
```bash
docker run --rm -i --name falco \
  --privileged \
  -v /var/run/docker.sock:/host/var/run/docker.sock \
  -v /proc:/host/proc:ro \
  -v "$PWD/falco-rules.yaml:/etc/falco/rules.d/dsl-lab-rules.yaml:ro" \
  falcosecurity/falco:latest \
  | tee ../../evidence/falco-$(date +%F).log
```

## Method
1. Start Falco and begin capturing to `evidence/`.
2. Run the full chain: `scripts/run-chain.sh` (or each `attacks/` step).
3. For every step, record whether a rule fired, which one, and the latency.
4. Repeat against `hardened.yml` and compare.

## Coverage map (fill from the captured logs)

| Chain step | Expected rule | Fired? | Notes |
|------------|---------------|:------:|-------|
| 02 RCE (shell in web) | DSL Shell In Container | ☐ | |
| 03a enumerate (capsh/mount/lsblk) | DSL Suspicious Tool In Container | ☐ | |
| 03b privileged mount (read shadow) | DSL Sensitive Host File Read | ☐ | |
| 04b docker.sock access | DSL Docker Socket Access | ☐ | |
| 04 launch host-mounting container | DSL Launch Privileged Or Mounting Container | ☐ | |
| 04c connect to 2375 | DSL Outbound Docker API Connection | ☐ | |

## Insight to report
- Which steps are **blind spots** (no rule fired) and why.
- Detection **latency** vs. time-to-escape (can you respond before host root?).
- Noise: false positives from normal container activity.
- What a defender gains by adding image scanning + config policy *before* runtime.
