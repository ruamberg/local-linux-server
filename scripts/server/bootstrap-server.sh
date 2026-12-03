#!/bin/sh
# bootstrap-server.sh — install & configure the linux-server from scratch.
#
# Runs ON THE SERVER (over SSH), as root or via sudo. This is the manual
# counterpart to the Ansible playbook (ansible/); both encode the same
# phases in TASKS.md. Re-run is safe — every step is idempotent.
#
# Usage:
#   ssh ruamberg@<server-ip> 'sudo sh -s' < bootstrap-server.sh
#   # or, already on the server:
#   sudo sh bootstrap-server.sh
#
# Covers the always-on core (Phases 3-6). DEFERRED to the end of the project,
# and therefore NOT run here: Caddy (8), Cloudflare Tunnel (9), USB backup (10).

set -eu

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

log "Checking we are root (or have sudo)"
if [ "$(id -u)" -ne 0 ]; then
    echo "error: run this via sudo (e.g. 'sudo sh bootstrap-server.sh')" >&2
    exit 1
fi

log "Phase 3 — Firewall: deny inbound, allow SSH"
apt-get update
apt-get install -y ufw nftables
ufw default deny incoming
ufw allow ssh
ufw --force enable
# Egress allow-list (DNS 53, NTP 123, HTTP 80, HTTPS 443 out; established/related in)
# NOTE: 80 is required — Ubuntu's default apt mirrors use HTTP.
nft add table inet filter 2>/dev/null || true
nft add chain inet filter out '{ type filter hook output priority 0 ; policy drop ; }' 2>/dev/null || true
nft add rule inet filter out ct state established,related accept 2>/dev/null || true
nft add rule inet filter out udp dport 53 accept 2>/dev/null || true
nft add rule inet filter out udp dport 123 accept 2>/dev/null || true
nft add rule inet filter out tcp dport 80 accept 2>/dev/null || true
nft add rule inet filter out tcp dport 443 accept 2>/dev/null || true

log "Phase 3 — DNS (systemd-resolved)"
systemctl enable --now systemd-resolved

log "Phase 4 — faasd + containerd"
# NOTE: confirm the install method against current faasd docs before relying on it.
if command -v faasd >/dev/null 2>&1 || [ -d /var/lib/faasd ]; then
    echo "faasd already present — skipping install"
else
    curl -sfL https://get.faasd.com | sh -s -
fi
systemctl enable --now faasd 2>/dev/null || true

log "Phase 6 — Postgres (apps + logs/metrics DBs)"
apt-get install -y postgresql
systemctl enable --now postgresql
sudo -u postgres psql -tc "SELECT 1 FROM pg_database WHERE datname='apps'" | grep -q 1 || \
    sudo -u postgres psql -c "CREATE DATABASE apps;"
sudo -u postgres psql -tc "SELECT 1 FROM pg_database WHERE datname='logs'" | grep -q 1 || \
    sudo -u postgres psql -c "CREATE DATABASE logs;"

log "Phase 6 — Vector → Postgres (logs/metrics shipper)"
if command -v vector >/dev/null 2>&1; then
    echo "vector already present — skipping install"
else
    curl --proto '=https' --tlsv1.2 -sSf https://sh.vector.dev | bash
fi
# TODO: drop a vector.toml here and enable the service once config is written.

log "Enable core services at boot"
systemctl enable ssh 2>/dev/null || true

log "Done. Verify with:"
echo "  sudo systemctl status faasd postgresql vector"
echo "  faas-cli list"
echo
echo "DEFERRED (run later, in order): Caddy (Phase 8), Cloudflare Tunnel (Phase 9), USB backup (Phase 10)."
