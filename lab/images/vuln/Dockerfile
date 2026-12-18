# =============================================================================
#  VULNERABLE-BY-DESIGN image  —  Pillar 1 (Image Security) demo target
#  LAB ONLY. Every line below is an intentional anti-pattern; comments say which.
# =============================================================================

# [BAD] Fat, older base image -> inherits a large number of OS-level CVEs.
#       Tag (not digest) pinned -> mutable, not reproducible.
FROM python:3.9-bullseye

# [BAD] Secret injected as a build/runtime ENV -> visible in `docker history`,
#       `docker inspect`, and the /debug endpoint of the app.
ENV DB_PASSWORD="S3cr3t-Lab-DB-Pass!" \
    INTERNAL_API_TOKEN="lab-tok-7f3a9c2e4b" \
    AWS_ACCESS_KEY_ID="AKIAIOSFODNN7EXAMPLE" \
    AWS_SECRET_ACCESS_KEY="wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"

# [BAD] Credentials written into an early layer, then "deleted" later. The delete
#       only hides them from the final filesystem — they REMAIN in this layer's
#       diff and are trivially recovered with `docker history` / dive / docker save.
RUN mkdir -p /root/.aws /root/.ssh && \
    printf '[default]\naws_access_key_id = AKIAIOSFODNN7EXAMPLE\naws_secret_access_key = wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY\n' > /root/.aws/credentials && \
    printf -- '-----BEGIN OPENSSH PRIVATE KEY-----\nLAB-ONLY-FAKE-KEY-DO-NOT-USE-b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAE\nAAAAAAAAAAEAAAAzAAAAC3NzaC1lZDI1NTE5AAAAIExampleLabKeyMaterial000\n-----END OPENSSH PRIVATE KEY-----\n' > /root/.ssh/id_rsa && \
    chmod 600 /root/.ssh/id_rsa

# Best-effort `ping` so the app's advertised function works (the injection demo
# works either way: if ping is absent, the payload's extra commands still run).
# Non-fatal (|| true) so a transient apt/network hiccup never breaks the build.
RUN (apt-get update && apt-get install -y --no-install-recommends iputils-ping \
     && rm -rf /var/lib/apt/lists/*) || true

# App dependencies — [BAD] old, known-vulnerable pins (feeds the scanner demo).
# Build context is the lab/ directory (see lab/compose/*.yml), so paths are
# relative to lab/.
WORKDIR /app
COPY targets/vuln-app/requirements.txt /app/requirements.txt
RUN pip install --no-cache-dir -r /app/requirements.txt

COPY targets/vuln-app/app.py /app/app.py

# [BAD] The "cleanup" layer. Secrets are gone from the final image's filesystem
#       but still present in the layer created above.
RUN rm -rf /root/.aws /root/.ssh

# [BAD] No USER directive -> the process (and any RCE) runs as root in-container.
# [BAD] No HEALTHCHECK, no least-privilege, listens on all interfaces.
EXPOSE 5000
CMD ["python", "/app/app.py"]
