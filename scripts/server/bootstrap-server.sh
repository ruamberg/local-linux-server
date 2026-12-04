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
fail() { printf '\033[1;31merror: %s\033[0m\n' "$*" >&2; exit 1; }

if [ "$(id -u)" -ne 0 ]; then
    fail "run via sudo (e.g. 'sudo sh bootstrap-server.sh')"
fi

# --- Phase 0: install everything FIRST (needs network), then harden. ---
# This ordering avoids the "firewall blocks the package install that set it up"
# trap. apt defaults to HTTP (80) mirrors.

log "Phase 6 — Postgres (install before egress lockdown)"
apt-get update
apt-get install -y postgresql

log "Phase 4 — faasd + containerd"
# Install faasd CE via the official git-clone method (get.faasd.com is deprecated).
# NOTE: faasd CE supports up to 15 functions and needs a stable internet connection.
if command -v faasd >/dev/null 2>&1 || [ -d /var/lib/faasd ]; then
    echo "faasd already present — skipping"
else
    echo "cloning faasd + running install.sh..."
    if ! command -v git >/dev/null 2>&1; then
        apt-get install -y git
    fi
    rm -rf /tmp/faasd
    git clone --depth=1 https://github.com/openfaas/faasd /tmp/faasd
    cd /tmp/faasd && ./hack/install.sh
fi

log "Phase 6 — Vector (logs/metrics shipper) via apt repo"
if command -v vector >/dev/null 2>&1; then
    echo "vector already present — skipping"
else
    echo "adding Vector apt repo + installing..."
    apt-get install -y curl gnupg
    # Vector's official repo installer (adds the repo + runs apt-get update).
    bash -c "$(curl -1sLf https://setup.vector.dev)"
    apt-get install -y vector
fi

# --- Phase 3: now harden the network (after installs succeeded). ---
log "Phase 3 — Firewall: deny inbound, allow SSH + faasd gateway"
apt-get install -y ufw nftables
ufw default deny incoming
ufw allow ssh
ufw allow 8080     # faasd gateway — needed for faas-cli (from the Mac) to reach it
ufw --force enable

log "Phase 3 — Egress allow-list (DNS 53, NTP 123, HTTP 80, HTTPS 443, SSH 22 out)"
# NOTE: 80 is required (apt HTTP mirrors); 443 (HTTPS/HCR); 22 (git over SSH).
nft add table inet filter 2>/dev/null || true
nft add chain inet filter out '{ type filter hook output priority 0 ; policy drop ; }' 2>/dev/null || true
nft add rule inet filter out ct state established,related accept 2>/dev/null || true
nft add rule inet filter out udp dport 53 accept 2>/dev/null || true
nft add rule inet filter out udp dport 123 accept 2>/dev/null || true
nft add rule inet filter out tcp dport 80 accept 2>/dev/null || true
nft add rule inet filter out tcp dport 443 accept 2>/dev/null || true
nft add rule inet filter out tcp dport 22 accept 2>/dev/null || true

log "Phase 3 — DNS (systemd-resolved)"
systemctl enable --now systemd-resolved

# --- Enable services + finish ---
log "Enable core services at boot + create databases"
systemctl enable --now postgresql
systemctl enable ssh 2>/dev/null || true

sudo -u postgres psql -tc "SELECT 1 FROM pg_database WHERE datname='apps'" | grep -q 1 || \
    sudo -u postgres psql -c "CREATE DATABASE apps;"
sudo -u postgres psql -tc "SELECT 1 FROM pg_database WHERE datname='logs'" | grep -q 1 || \
    sudo -u postgres psql -c "CREATE DATABASE logs;"

log "Done. Verify ON THE SERVER with:"
echo "  sudo systemctl status faasd postgresql"
echo "  command -v faasd vector"
echo
echo "Verify FROM YOUR MAC (control machine):"
echo "  # NOTE: faasd has NO /healthz endpoint — use /system/functions (expect 401 until you log in)"
echo "  curl -sI http://192.168.178.100:8080/system/functions"
echo "  export OPENFAAS_URL=http://<server-ip>:8080"
echo "  cat /var/lib/faasd/secrets/basic-auth-password   # on server, for the admin password"
echo "  faas-cli login --username admin --password-stdin"
echo "  faas-cli list"
echo
echo "DEFERRED (run later, in order): Caddy (8), Cloudflare Tunnel (9), USB backup (10)."
echo "TODO: write vector.toml and enable the vector service (Vector is installed but NOT configured)."
