#!/bin/sh
# create-user.sh — provision the Ansible deploy user on the server.
#
# Creates the non-root sudo user that ansible/hosts.yml expects
# (ansible_user: deploy). This mirrors TASKS.md Phase 1 "create a non-root
# sudo user".
#
# Runs ON THE SERVER, as root (via sudo).
#
# Usage:
#   sudo sh create-user.sh                 # uses the defaults below
#   sudo sh create-user.sh myuser          # create a different user
#
# Notes:
#   - Generates an SSH key for the user (for pull-based Git access later).
#   - Grants passwordless sudo via /etc/sudoers.d (so Ansible become works).
#   - Does NOT set a password — login is via SSH key only (key-only hardening).

set -eu

USERNAME="${1:-deploy}"
SUDOERS_FILE="/etc/sudoers.d/$USERNAME"

if [ "$(id -u)" -ne 0 ]; then
    echo "error: run via sudo" >&2
    exit 1
fi

if id "$USERNAME" >/dev/null 2>&1; then
    echo "user '$USERNAME' already exists — skipping creation"
else
    echo "creating user '$USERNAME'"
    useradd --create-home --shell /bin/bash "$USERNAME"
fi

# Add to sudo + grant passwordless sudo (required for ansible become).
grep -q "^$USERNAME " /etc/sudoers.d/99-ansible 2>/dev/null || true
if [ ! -f "$SUDOERS_FILE" ]; then
    echo "$USERNAME ALL=(ALL) NOPASSWD:ALL" > "$SUDOERS_FILE"
    chmod 440 "$SUDOERS_FILE"
    echo "passwordless sudo granted"
fi

# Generate an SSH key for the user (for Git/GHCR pull access later).
HOME_DIR="$(getent passwd "$USERNAME" | cut -d: -f6)"
if [ ! -f "$HOME_DIR/.ssh/id_ed25519" ]; then
    mkdir -p "$HOME_DIR/.ssh"
    chmod 700 "$HOME_DIR/.ssh"
    ssh-keygen -t ed25519 -N '' -C "$USERNAME@$(hostname)" -f "$HOME_DIR/.ssh/id_ed25519"
    chown -R "$USERNAME:$USERNAME" "$HOME_DIR/.ssh"
    echo "SSH key generated"
else
    echo "SSH key already exists — skipping"
fi

echo
echo "==> User '$USERNAME' ready."
echo "    Public key (add to GitHub for pull access):"
cat "$HOME_DIR/.ssh/id_ed25519.pub"
