#!/usr/bin/env bash
# =============================================================================
#  03a — IN-CONTAINER ENUMERATION. Run this INSIDE a compromised container to
#  decide which escape path is open. (A mini deepce.)  LAB ONLY.
#       bash enumerate.sh
# =============================================================================
set -uo pipefail
ok() { printf '  \033[0;32m[+]\033[0m %s\n' "$*"; }
no() { printf '  \033[0;90m[-]\033[0m %s\n' "$*"; }
hit(){ printf '  \033[1;31m[!]\033[0m %s\n' "$*"; }
sec(){ printf '\n\033[1;36m== %s ==\033[0m\n' "$*"; }

PATH_A=0; PATH_B=0; PATH_C=0

sec "Identity"
id 2>/dev/null; echo "hostname: $(hostname)"; echo "kernel: $(uname -r)"

sec "Am I in a container?"
if [ -f /.dockerenv ]; then ok "/.dockerenv present (Docker container)"; fi
grep -qa 'docker\|containerd\|kubepods' /proc/1/cgroup 2>/dev/null && ok "cgroup shows container runtime" || no "cgroup inconclusive"

sec "Capabilities"
caphex=$(grep -i '^CapEff' /proc/self/status | awk '{print $2}')
echo "  CapEff = $caphex"
if command -v capsh >/dev/null 2>&1; then capsh --decode=0x"$caphex" 2>/dev/null | sed 's/^/  /'; fi
capbit() { local b=$1; (( 0x$caphex & (1 << b) )) && return 0 || return 1; }
FULL="0000003fffffffff"; [ "${caphex,,}" = "000001ffffffffff" ] || [ "${caphex,,}" = "$FULL" ] && { hit "FULL capability set (strongly suggests --privileged)"; PATH_A=1; }
capbit 21 && { hit "CAP_SYS_ADMIN present (mount/cgroup escapes)"; PATH_A=1; } || no "no CAP_SYS_ADMIN"
capbit 2  && hit "CAP_DAC_READ_SEARCH present (host file read / shocker-style)" || true
capbit 19 && hit "CAP_SYS_PTRACE present" || true
capbit 16 && hit "CAP_SYS_MODULE present (load kernel module -> host code exec)" || true

sec "Seccomp / privileges"
grep -i '^Seccomp:' /proc/self/status | sed 's/^/  /'
grep -i '^NoNewPrivs:' /proc/self/status | sed 's/^/  /'

sec "Docker socket"
if [ -S /var/run/docker.sock ]; then
  hit "/var/run/docker.sock is mounted"
  if [ -w /var/run/docker.sock ]; then hit "...and WRITABLE -> path B (socket) is open"; PATH_B=1
  else no "socket present but not writable"; fi
else no "no docker.sock"; fi

sec "Dangerous mounts"
grep -E ' / | /host| /mnt/host|/var/run/docker.sock' /proc/1/mountinfo 2>/dev/null | sed 's/^/  /' | head
ls -la /dev/sda* /dev/nvme* /dev/mapper/* 2>/dev/null | sed 's/^/  /' && { ok "host block devices visible (mountable if privileged) -> path A"; } || no "no host block devices visible"

sec "Docker API reachable on the network? (path C)"
check_api() { # host port
  (exec 3<>"/dev/tcp/$1/$2") 2>/dev/null && { hit "Docker API reachable at $1:$2 -> path C is open"; PATH_C=1; exec 3>&- ; } || no "no API at $1:$2"
}
for t in api-exposed 172.17.0.1 127.0.0.1; do check_api "$t" 2375; done

sec "Baked-in / env secrets"
env | grep -Ei 'key|token|pass|secret|aws' | sed 's/^/  /' || no "no obvious env secrets"

sec "OBSERVED FACTS -> candidate escape paths (verify by running the PoC)"
[ $PATH_A = 1 ] && echo "  A) capabilities allow mount-based escape -> escape-privileged.sh / escape-cap-sys-admin.sh"
[ $PATH_B = 1 ] && echo "  B) writable docker.sock observed         -> ../04-socket-pivot/escape-docker-sock.sh"
[ $PATH_C = 1 ] && echo "  C) Docker API reachable on network       -> ../04-socket-pivot/escape-tcp-2375.sh <host>"
[ $((PATH_A+PATH_B+PATH_C)) -eq 0 ] && echo "  (no obvious path from in-container signals — corroborate with host-side inspect)"
echo
echo "These are observations, not confirmations. A reachable API port is TCP"
echo "reachability only; a capability mask suggests but does not prove privilege."
exit 0
