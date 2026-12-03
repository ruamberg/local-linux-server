#!/bin/sh
# Enable core services to start automatically at boot.
#
# Ensures the server is headless-ready: SSH (and other always-on services)
# come up on boot without any console login.
#
# Usage:
#   sudo ./enable-services.sh          # enable SSH (the minimum for headless SSH access)
#   sudo ./enable-services.sh --all    # enable SSH + the full service set as they're added
#
# Run this ON THE SERVER (over SSH), not on the control machine.

set -eu

# Core service that must be up for headless access.
SERVICES="ssh"

# Services that belong here as they get deployed (kept commented until they
# actually exist as systemd units, to avoid enabling nonexistent units).
# SERVICES="$SERVICES faasd postgresql vector cloudflared"

enable_one() {
    unit="$1"
    if systemctl list-unit-files | grep -q "^${unit}\."; then
        echo "enabling: $unit"
        systemctl enable "$unit"
    else
        echo "skip: $unit (no such unit yet)"
    fi
}

for svc in $SERVICES; do
    enable_one "$svc"
done

echo
echo "done — current state:"
for svc in $SERVICES; do
    printf '%-16s %s\n' "$svc:" "$(systemctl is-enabled "$svc" 2>/dev/null || echo 'n/a')"
done

echo
echo "Tip: run 'systemctl list-unit-files | grep ssh' to also check ssh.socket."
