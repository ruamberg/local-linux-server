#!/bin/sh
# create-ansible-user.sh — create the dedicated 'ansible' user Ansible logs in as.
#
# Run ON THE SERVER, once, via sudo. Idempotent — safe to re-run.
#
# What it does:
#   - creates user 'ansible' (no password — SSH key login only)
#   - authorizes an SSH public key for it (default: the same keys that can
#     already log in as you, i.e. your Mac's key)
#   - grants passwordless sudo via /etc/sudoers.d/ansible (validated with visudo)
#
# Usage:
#   sudo sh scripts/server/create-ansible-user.sh                 # reuse your authorized_keys
#   sudo sh scripts/server/create-ansible-user.sh /path/key.pub   # use a specific public key
#
# Then, from the Mac:
#   ssh ansible@<server-ip> 'sudo -n true && echo sudo-ok'

set -eu

USER_NAME=ansible
SUDOERS=/etc/sudoers.d/$USER_NAME

if [ "$(id -u)" -ne 0 ]; then
    echo "error: run via sudo" >&2
    exit 1
fi

# Which public key(s) to authorize.
if [ $# -ge 1 ]; then
    KEYS=$1
else
    [ -n "${SUDO_USER:-}" ] || { echo "error: run via sudo, or pass a .pub file" >&2; exit 1; }
    KEYS="$(getent passwd "$SUDO_USER" | cut -d: -f6)/.ssh/authorized_keys"
fi
[ -s "$KEYS" ] || { echo "error: no public key at $KEYS" >&2; exit 1; }

if id "$USER_NAME" >/dev/null 2>&1; then
    echo "user '$USER_NAME' exists — skipping creation"
else
    useradd --create-home --shell /bin/bash "$USER_NAME"
    echo "created user '$USER_NAME' (password locked: key login only)"
fi

HOME_DIR=$(getent passwd "$USER_NAME" | cut -d: -f6)
install -d -m 700 -o "$USER_NAME" -g "$USER_NAME" "$HOME_DIR/.ssh"
install -m 600 -o "$USER_NAME" -g "$USER_NAME" "$KEYS" "$HOME_DIR/.ssh/authorized_keys"
echo "authorized key(s) from $KEYS"

# Write to a temp file and validate first: a broken sudoers file breaks sudo.
TMP=$(mktemp)
echo "$USER_NAME ALL=(ALL) NOPASSWD:ALL" > "$TMP"
visudo -cf "$TMP" >/dev/null
install -m 440 -o root -g root "$TMP" "$SUDOERS"
rm -f "$TMP"
echo "passwordless sudo granted ($SUDOERS)"

echo
echo "Done. Test from the Mac:"
echo "  ssh $USER_NAME@<server-ip> 'sudo -n true && echo sudo-ok'"
