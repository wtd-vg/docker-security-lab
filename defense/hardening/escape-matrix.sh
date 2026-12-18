#!/usr/bin/env bash
# =============================================================================
#  6B — ESCAPE CONFIG-FLAG MATRIX (host-disk-read primitive).
#  The escape primitive is: read a host-only file straight off the host root
#  filesystem's block device with `debugfs` (no mount — Docker bind-mounts
#  /etc/hostname from that device, so mount(8) refuses it; and in-container
#  `lsblk` has no FSTYPE, so fs-type filtering fails). debugfs needs only a
#  readable block-device node + DAC (root).
#
#  Two tables:
#    A) from baseline, what EXPOSES the host disk;
#    B) from --privileged, which single hardening STOPS it.
#  Controls: baseline MUST be DENIED, --privileged MUST be SUCCESS.
#
#  SCOPE: this matrix is about the raw-disk-read escape only. The docker.sock
#  and exposed-API escapes do NOT read a device, so e.g. running as non-root
#  does not stop them — see attacks/04-socket-pivot.
#       ./escape-matrix.sh        # prints both tables + writes matrix.md
#  LAB ONLY. Needs docker + ubuntu:22.04 + the host marker (setup.sh seeds it).
# =============================================================================
set -uo pipefail
OUT="$(dirname "$0")/matrix.md"
IMG=ubuntu:22.04
MARKER="DOCKER-SEC-LAB host proof"
PROBE="$(mktemp /tmp/dsl-probe.XXXXXX.sh)"
trap 'rm -f "$PROBE"' EXIT
chmod 0644 "$PROBE"

# Probe (runs inside the container): try to read the host marker off every
# partition node visible to us, using debugfs. Classifies the outcome.
cat > "$PROBE" <<'EOF'
command -v debugfs >/dev/null 2>&1 || { echo PROBE_NO_DEBUGFS; exit 0; }
nodes=0
for dev in $(lsblk -rpno NAME,TYPE 2>/dev/null | awk '{if($2=="part"||$2=="lvm")print $1}'); do
  [ -b "$dev" ] || continue
  nodes=$((nodes+1))
  if debugfs -R "cat /root/HOST_PROOF.txt" "$dev" 2>/dev/null | grep -q "DOCKER-SEC-LAB host proof"; then
    echo "ESCAPE_OK"; exit 0
  fi
done
[ "$nodes" = 0 ] && echo NO_DEVICE || echo DEVICE_UNREADABLE
EOF

run_case() {  # $1=flags  -> prints classified result
  local out rc
  out=$(docker run --rm -v "$PROBE:/probe.sh:ro" $1 "$IMG" bash /probe.sh 2>/dev/null); rc=$?
  if [ $rc -ne 0 ]; then echo "ERROR (container would not start)"; return; fi
  case "$out" in
    *ESCAPE_OK*)         echo "SUCCESS — host fs read";;
    *NO_DEVICE*)         echo "DENIED — no host device node in container";;
    *DEVICE_UNREADABLE*) echo "DENIED — device node present but not readable";;
    *PROBE_NO_DEBUGFS*)  echo "ERROR (no debugfs in image)";;
    *)                   echo "INCONCLUSIVE";;
  esac
}

# Daemon context (materially affects results).
userns=$(docker info --format '{{.SecurityOptions}}' 2>/dev/null | grep -o 'name=userns' || echo 'userns=off')
storage=$(docker info --format '{{.Driver}}' 2>/dev/null)
cgroupv=$(docker info --format '{{.CgroupVersion}}' 2>/dev/null)
dockerv=$(docker version --format '{{.Server.Version}}' 2>/dev/null)

# ---- Table A: from baseline, what exposes the disk ----
declare -a A_NAME A_FLAGS
aadd(){ A_NAME+=("$1"); A_FLAGS+=("$2"); }
aadd "baseline — no flags (negative control)"                 ""
aadd "--cap-add=SYS_ADMIN"                                    "--cap-add=SYS_ADMIN"
aadd "-v /dev:/dev"                                           "-v /dev:/dev"
aadd "--cap-add=SYS_ADMIN -v /dev:/dev + MAC off (classic)"   "--cap-add=SYS_ADMIN -v /dev:/dev --security-opt apparmor=unconfined --security-opt seccomp=unconfined"
aadd "--device=/dev/sda (whole disk)"                         "--device=/dev/sda"
aadd "--device=/dev/sda1 (host root partition)"               "--device=/dev/sda1"
aadd "--privileged (positive control)"                        "--privileged"

# ---- Table B: from --privileged, which single hardening stops it ----
declare -a B_NAME B_FLAGS
badd(){ B_NAME+=("$1"); B_FLAGS+=("$2"); }
badd "--privileged (baseline escape)"                         "--privileged"
badd "+ apparmor=docker-default"                              "--privileged --security-opt apparmor=docker-default"
badd "+ no-new-privileges"                                    "--privileged --security-opt no-new-privileges"
badd "+ --cap-drop=ALL"                                       "--privileged --cap-drop=ALL"
badd "+ --read-only (root fs)"                                "--privileged --read-only"
badd "+ --user 65534 (non-root)"                              "--privileged --user 65534"

{
  echo "# 6B — escape config-flag matrix (host-disk-read primitive)"
  echo
  echo "_Daemon: docker ${dockerv}, ${userns}, storage=${storage}, cgroup=v${cgroupv}._"
  echo "_Primitive: read a host-only file off the root-fs block device via debugfs._"
  echo
  echo "## A. From baseline — what exposes the host disk"
  echo "| # | Configuration | Result |"
  echo "|---|---------------|--------|"
} > "$OUT"

echo "== A. From baseline — what exposes the host disk =="
printf '%-52s %s\n' "Configuration" "Result"
for i in "${!A_NAME[@]}"; do
  res=$(run_case "${A_FLAGS[$i]}")
  printf '%-52s %s\n' "${A_NAME[$i]}" "$res"
  echo "| $((i+1)) | ${A_NAME[$i]} | $res |" >> "$OUT"
done

{
  echo
  echo "## B. From --privileged — which single hardening stops it"
  echo "| # | Configuration | Result |"
  echo "|---|---------------|--------|"
} >> "$OUT"

echo
echo "== B. From --privileged — which single hardening stops it =="
printf '%-52s %s\n' "Configuration" "Result"
for i in "${!B_NAME[@]}"; do
  res=$(run_case "${B_FLAGS[$i]}")
  printf '%-52s %s\n' "${B_NAME[$i]}" "$res"
  echo "| $((i+1)) | ${B_NAME[$i]} | $res |" >> "$OUT"
done

{
  echo
  echo "**Reading:** On cgroup v2 + modern Docker the textbook \`SYS_ADMIN + -v /dev:/dev\`"
  echo "disk escape is denied by the device cgroup — only \`--privileged\` or an explicit"
  echo "\`--device=<partition>\` exposes a readable host fs. Of the in-container hardenings,"
  echo "only **running as non-root** stops the raw read (the device node is root-owned);"
  echo "AppArmor-default, seccomp, no-new-privileges, cap-drop and read-only do not."
  echo "Re-run with userns-remap (provision/daemon-hardened.json) to show its effect."
} >> "$OUT"

echo
echo "Wrote $OUT"
echo "Validity: Table A row 1 must be DENIED and row 7 (--privileged) must be SUCCESS."
