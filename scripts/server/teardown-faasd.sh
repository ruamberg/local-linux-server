#!/bin/sh
# teardown-faasd.sh — remove faasd + containerd completely from the server.
#
# Run ON THE SERVER, as root (via sudo). Removes the faasd service/units,
# binaries, data, and the containerd runtime it installed. Postgres and Vector
# are NOT touched (they are shared and reused by Kubernetes/etc).
#
# Usage:
#   sudo sh teardown-faasd.sh

set -eu

log() { printf '\n\033[1;33m==> %s\033[0m\n' "$*"; }

if [ "$(id -u)" -ne 0 ]; then
    echo "error: run via sudo" >&2
    exit 1
fi

log "Stopping + disabling faasd and containerd"
systemctl stop faasd 2>/dev/null || true
systemctl stop faasd-provider 2>/dev/null || true
systemctl stop containerd 2>/dev/null || true
systemctl disable faasd 2>/dev/null || true
systemctl disable faasd-provider 2>/dev/null || true
systemctl disable containerd 2>/dev/null || true

log "Killing any stray processes"
pkill -9 -f faasd 2>/dev/null || true
pkill -9 -f faasd-provider 2>/dev/null || true
pkill -9 -f containerd 2>/dev/null || true
pkill -9 -f containerd-shim 2>/dev/null || true
sleep 3

log "Removing faasd systemd units + binaries + data"
rm -f /etc/systemd/system/faasd.service
rm -f /etc/systemd/system/faasd-provider.service
rm -f /usr/local/bin/faasd
rm -f /usr/local/bin/faasd-provider
rm -f /usr/local/bin/containerd
rm -f /usr/local/bin/containerd-shim
rm -f /usr/local/bin/containerd-shim-runc-v2
rm -f /usr/local/bin/ctr
rm -f /usr/local/bin/runc
rm -rf /var/lib/faasd
rm -rf /etc/cni
rm -rf /var/lib/cni
rm -rf /run/containerd
rm -rf /run/cni
rm -rf /opt/cni
systemctl daemon-reload

log "Removing leftover NAT/CNI iptables rules (rebuilt by k3s later)"
# Best-effort flush of rules faasd/CNI may have left behind.
iptables -t nat -F 2>/dev/null || true
iptables -t filter -F 2>/dev/null || true
nft flush ruleset 2>/dev/null || true

log "Done. faasd + containerd removed."
echo
echo "Remaining (kept): Postgres, Vector, ufw."
echo "Verify with:"
echo "  command -v faasd containerd ctr || echo 'faasd tooling removed'"
echo "  systemctl list-units | grep -i faasd || echo 'no faasd units'"
