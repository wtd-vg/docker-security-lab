# =============================================================================
#  HARDENED image  —  Pillar 1 (Image Security) "good" contrast + scanner demo
#  Build context is the lab/ directory. Runs the SAME app as the vuln image on
#  purpose: it shows that image hardening shrinks the attack surface (no shell,
#  no secrets, non-root, tiny CVE footprint) even when the app code is unchanged.
# =============================================================================

# ---- build stage: install pure-python deps into a relocatable dir -----------
# [GOOD] slim, current base; pin by digest in production (see note at bottom).
FROM python:3.11-slim-bookworm AS builder
WORKDIR /app
COPY images/hardened/requirements.txt /app/requirements.txt
# --target keeps deps self-contained so we can copy them into distroless.
RUN pip install --no-cache-dir --target=/app/deps -r /app/requirements.txt

# ---- runtime stage: distroless, non-root, no shell, no package manager ------
# [GOOD] Minimal base: no shell, no apt, no coreutils -> command-injection RCE
#        has nothing to execute, and the CVE surface is tiny.
FROM gcr.io/distroless/python3-debian12:nonroot
WORKDIR /app
ENV PYTHONPATH=/app/deps \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1
COPY --from=builder /app/deps /app/deps
COPY targets/vuln-app/app.py /app/app.py

# [GOOD] Explicit non-root user (distroless 'nonroot' = uid 65532).
USER 65532:65532
EXPOSE 5000

# [GOOD] A real HEALTHCHECK (pure-python, no shell needed).
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD ["python3", "-c", "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:5000/healthz').status==200 else 1)"]

ENTRYPOINT ["python3", "/app/app.py"]

# -----------------------------------------------------------------------------
# Production note: pin bases by digest, e.g.
#   FROM python:3.11-slim-bookworm@sha256:<digest> AS builder
#   FROM gcr.io/distroless/python3-debian12:nonroot@sha256:<digest>
# and sign/verify with cosign. See defense/hardening/README.md.
# -----------------------------------------------------------------------------
