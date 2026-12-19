"""Experiment 6D. Run on the isolated Linux lab VM with both images built."""
import csv
import json
import math
import os
import platform
import subprocess
import sys
import time
from datetime import datetime, timezone
from http.client import HTTPConnection, HTTPException
from pathlib import Path
from statistics import mean, median

ROOT = Path(__file__).resolve().parents[2]
PAIRS, WARMUP, REQUESTS = 6, 20, 500
IMAGES = {"vulnerable": "docker-sec-lab/vuln-web:latest",
          "hardened": "docker-sec-lab/hardened-web:latest"}
# Mirror the web service restrictions only. No other Compose services are needed.
HARDENING = ["--user=65532:65532", "--cap-drop=ALL", "--read-only",
             "--security-opt=no-new-privileges=true", "--security-opt=apparmor=docker-default",
             "--pids-limit=128", "--tmpfs=/tmp:size=16m"]
MIB = 1024 ** 2


def docker(*args):
    return subprocess.check_output(
        ["docker", "--host=unix:///var/run/docker.sock", *args],
        text=True, timeout=45).strip()


def get(port, path):
    conn = HTTPConnection("127.0.0.1", port, timeout=2)
    try:
        conn.request("GET", path)
        response = conn.getresponse()
        body = response.read()
        valid = (body == b"ok\n" if path == "/healthz"
                 else b"<title>Lab Ping Tool</title>" in body)
        return response.status == 200 and valid
    except (OSError, HTTPException):
        return False
    finally:
        conn.close()


def cgroup(pid):
    for line in Path(f"/proc/{pid}/cgroup").read_text().splitlines():
        if line.startswith("0::/") and line != "0::/":
            return Path("/sys/fs/cgroup") / line[4:]
    raise RuntimeError("Run on the Linux VM host with cgroup v2.")


def cpu_seconds(group):
    values = dict(line.split() for line in (group / "cpu.stat").read_text().splitlines())
    return int(values["usage_usec"]) / 1e6


def measure(port, group):
    checks = [get(port, path) for path in ("/healthz", "/")]
    if not all(get(port, "/") for _ in range(WARMUP)):
        raise RuntimeError("Home page failed during warm-up. Check the app before comparing.")
    samples, memory, successes = [], [], 0
    cpu_start = cpu_seconds(group)
    start = time.perf_counter()
    for i in range(REQUESTS):
        before = time.perf_counter()
        ok = get(port, "/")
        samples.append(1000 * (time.perf_counter() - before))
        successes += ok
        if (i + 1) % 10 == 0:
            memory.append(int((group / "memory.current").read_text()) / MIB)
    elapsed = time.perf_counter() - start
    cpu = cpu_seconds(group) - cpu_start
    return dict(mean_ms=mean(samples), p95_ms=sorted(samples)[math.ceil(.95 * REQUESTS) - 1],
                cpu_pct=100 * cpu / elapsed, memory_MiB=mean(memory),
                success_pct=100 * successes / REQUESTS, checks_passed=sum(checks))


def run_web(name, image):
    flags = HARDENING if name == "hardened" else []
    cid = docker("create", "--pull=never", "--no-healthcheck",
                 "--publish=127.0.0.1::5000", *flags, image["Id"])
    try:
        start = time.perf_counter()
        docker("start", cid)
        info = json.loads(docker("container", "inspect", cid))[0]
        port = int(info["NetworkSettings"]["Ports"]["5000/tcp"][0]["HostPort"])
        while not get(port, "/healthz"):
            if time.perf_counter() - start > 20:
                raise RuntimeError(f"{name} did not become ready")
            time.sleep(.02)
        ready_ms = (time.perf_counter() - start) * 1000
        return dict(image_MiB=image["Size"] / MIB, ready_ms=ready_ms,
                    **measure(port, cgroup(info["State"]["Pid"])))
    finally:
        docker("rm", "-f", cid)


def failed(rows):
    return any(r["checks_passed"] != 2 or r["success_pct"] != 100 for r in rows)


def summary(rows):
    lines = ["# 6D — Web performance", "",
             "Median [min, max] across rounds. Delta is the median of paired changes.",
             "CPU is % of one core. Latency includes failed requests.", "",
             "| Metric | Vulnerable | Hardened | Change |", "|---|---:|---:|---:|"]

    def describe(values):
        return f"{median(values):.3f} [{min(values):.3f}, {max(values):.3f}]"

    pairs = {n: {r["profile"]: r for r in rows if r["pair"] == n}
             for n in sorted({r["pair"] for r in rows})}
    for key in rows[0]:
        if key in ("pair", "profile"):
            continue
        a = [pair["vulnerable"][key] for pair in pairs.values()]
        b = [pair["hardened"][key] for pair in pairs.values()]
        if key in ("success_pct", "checks_passed"):
            unit = " pp" if key == "success_pct" else " checks"
            delta = f"{median(y-x for x, y in zip(a, b)):+.2f}" + unit
        elif min(a) > 0:
            delta = f"{median(100 * (y/x-1) for x, y in zip(a, b)):+.2f}%"
        else:
            delta = "N/A"
        lines.append(f"| {key} | {describe(a)} | {describe(b)} | {delta} |")
    if failed(rows):
        lines += ["", "**Failed requests or smoke checks. Investigate before comparing speed.**"]
    lines += ["", "Web profiles only. Image, runtime and controls change together.",
              "Read runs.csv for individual rounds and manifest.json for the setup."]
    return "\n".join(lines) + "\n"


def main():
    if not Path("/sys/fs/cgroup/cgroup.controllers").exists():
        raise RuntimeError("Use the isolated Linux lab VM with cgroup v2.")
    images = {}
    for name, tag in IMAGES.items():
        data = json.loads(docker("image", "inspect", tag))[0]
        images[name] = dict(tag=tag, Id=data["Id"], Size=data["Size"])
    out = ROOT / "evidence" / datetime.now(timezone.utc).strftime("6d-%Y%m%dT%H%M%SZ")
    out.mkdir(parents=True)
    print(out, flush=True)
    manifest = dict(images=images, kernel=platform.release(), cpus=os.cpu_count(),
                    ram=os.sysconf("SC_PHYS_PAGES") * os.sysconf("SC_PAGE_SIZE"),
                    docker=docker("version", "--format", "{{.Server.Version}}"),
                    pairs=PAIRS, warmup=WARMUP, requests=REQUESTS, concurrency=1,
                    path="/", healthcheck=False, hardened_flags=HARDENING)
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    return run_pairs(out, images)


def run_pairs(out, images):
    rows = []
    with (out / "runs.csv").open("w", newline="", encoding="utf-8") as stream:
        for n in range(1, PAIRS + 1):
            for name in (list(images) if n % 2 else list(reversed(images))):
                print(f"Pair {n}/{PAIRS}: {name}", flush=True)
                row = dict(pair=n, profile=name, **run_web(name, images[name]))
                if not rows:
                    writer = csv.DictWriter(stream, fieldnames=list(row))
                    writer.writeheader()
                writer.writerow(row)
                stream.flush()
                rows.append(row)
    report = summary(rows)
    (out / "comparison.md").write_text(report, encoding="utf-8")
    print(report)
    return int(failed(rows))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, RuntimeError, subprocess.SubprocessError, KeyError, TypeError) as exc:
        sys.exit(f"6D incomplete: {exc}")
