#!/usr/bin/env python3
"""
LAB ONLY — deliberately vulnerable web application for the Docker Security project.

Demonstrates, on purpose:
  1. OS command injection -> remote code execution   (GET /ping?host=...)
  2. Secret leakage via the environment               (GET /debug)
  3. Runs as root inside the container (see Dockerfile)

DO NOT deploy this anywhere reachable from a real network. It exists only to be
attacked inside the isolated lab VM. See PROJECT-BLUEPRINT.md and attacks/README.md.
"""
import os
import subprocess

from flask import Flask, request

app = Flask(__name__)

INDEX = """<!doctype html>
<title>Lab Ping Tool</title>
<h2>Internal Network Ping Tool <small>(LAB ONLY — vulnerable by design)</small></h2>
<form action="/ping" method="get">
  Host: <input name="host" value="127.0.0.1" size="40">
  <button type="submit">Ping</button>
</form>
<p>Endpoints: <code>/ping?host=</code> (command injection) &middot;
<code>/debug</code> (environment dump)</p>
"""


@app.route("/")
def index():
    return INDEX


@app.route("/ping")
def ping():
    host = request.args.get("host", "127.0.0.1")
    # !! VULNERABLE !! Unsanitised user input concatenated into a shell command.
    # Example exploit:  /ping?host=127.0.0.1;id    or   /ping?host=;cat /etc/passwd
    try:
        out = subprocess.run(
            "ping -c 1 " + host,
            shell=True,
            capture_output=True,
            text=True,
            timeout=15,
        )
        body = (out.stdout or "") + (out.stderr or "")
    except Exception as exc:  # noqa: BLE001 - lab code
        body = f"error: {exc}"
    return "<pre>" + body + "</pre>"


@app.route("/debug")
def debug():
    # !! VULNERABLE !! Dumps the full environment, including any baked-in secrets.
    lines = "\n".join(f"{k}={v}" for k, v in sorted(os.environ.items()))
    return "<pre>" + lines + "</pre>"


@app.route("/healthz")
def healthz():
    return "ok\n"


if __name__ == "__main__":
    # Bind on all interfaces so the lab network can reach it.
    app.run(host="0.0.0.0", port=5000)
