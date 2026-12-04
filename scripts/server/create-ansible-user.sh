#!/bin/sh
# create-ansible-user.sh — (re)create the dedicated 'ansible' user Ansible logs in as.
#
# Run ON THE SERVER, logged in as yourself (not as 'ansible'), via sudo.
#
# What it does:
#   1. deletes an existing 'ansible' user (+ home + sudoers), after you confirm
#   2. creates 'ansible' with no password (SSH key login only)
#   3. asks you to PASTE the public key made by scripts/mac/create-ansible-key.sh
#      — only that key is authorized; existing keys (yours) are refused
#   4. restricts the key to the LAN (from="..."), so a leaked key is useless outside
#   5. grants passwordless sudo via /etc/sudoers.d/ansible (validated with visudo)
#
# Usage:
#   sudo sh scripts/server/create-ansible-user.sh
#   LAN_CIDR=10.0.0.0/24 sudo -E sh scripts/server/create-ansible-user.sh   # other LAN

set -eu

USER_NAME=ansible
SUDOERS=/etc/sudoers.d/$USER_NAME
LAN_CIDR="${LAN_CIDR:-192.168.178.0/24}"

die() { echo "error: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "run via sudo"
[ "${SUDO_USER:-}" != "$USER_NAME" ] || die "run this as your own user, not as '$USER_NAME'"

# --- 1. Remove the old user ------------------------------------------------
if id "$USER_NAME" >/dev/null 2>&1; then
    printf "User '%s' exists. Delete it (home dir + sudoers) and recreate? [y/N] " "$USER_NAME"
    read -r answer < /dev/tty
    [ "$answer" = "y" ] || [ "$answer" = "Y" ] || die "aborted"
    pkill -KILL -u "$USER_NAME" 2>/dev/null || true   # userdel refuses while it has processes
    userdel --remove "$USER_NAME" 2>/dev/null || userdel "$USER_NAME"
    rm -f "$SUDOERS"
    echo "deleted user '$USER_NAME'"
fi

# --- 2. Ask for the public key ---------------------------------------------
echo
echo "Paste the PUBLIC key for '$USER_NAME' (one line, from ~/.ssh/ansible_ed25519.pub on the Mac):"
read -r KEY < /dev/tty

TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT
printf '%s\n' "$KEY" > "$TMP"

# Must be exactly one valid public key (ssh-keygen -l fails on garbage/private keys).
[ "$(wc -l < "$TMP")" -eq 1 ] || die "expected exactly one line"
ssh-keygen -l -f "$TMP" >/dev/null 2>&1 || die "not a valid SSH public key"

# Refuse keys that already log in as someone else — this key must be Ansible's own.
KEY_BODY=$(awk '{print $2}' "$TMP")
for f in /root/.ssh/authorized_keys /home/*/.ssh/authorized_keys; do
    [ -f "$f" ] || continue
    if grep -qF "$KEY_BODY" "$f"; then
        die "this key is already authorized in $f — create a dedicated one with scripts/mac/create-ansible-key.sh"
    fi
done

# --- 3. Create the user ----------------------------------------------------
useradd --create-home --shell /bin/bash "$USER_NAME"
HOME_DIR=$(getent passwd "$USER_NAME" | cut -d: -f6)
install -d -m 700 -o "$USER_NAME" -g "$USER_NAME" "$HOME_DIR/.ssh"
printf 'from="%s" %s\n' "$LAN_CIDR" "$KEY" > "$HOME_DIR/.ssh/authorized_keys"
chown "$USER_NAME:$USER_NAME" "$HOME_DIR/.ssh/authorized_keys"
chmod 600 "$HOME_DIR/.ssh/authorized_keys"
echo "created '$USER_NAME' (no password); key $(ssh-keygen -l -f "$TMP" | awk '{print $2}') allowed from $LAN_CIDR"

# --- 4. Passwordless sudo (validate before installing: a bad file breaks sudo) ---
echo "$USER_NAME ALL=(ALL) NOPASSWD:ALL" > "$TMP"
visudo -cf "$TMP" >/dev/null
install -m 440 -o root -g root "$TMP" "$SUDOERS"
echo "passwordless sudo granted ($SUDOERS)"

echo
echo "Done. Test from the Mac:"
echo "  ssh -i ~/.ssh/ansible_ed25519 -o IdentitiesOnly=yes $USER_NAME@<server-ip> 'sudo -n true && echo sudo-ok'"
