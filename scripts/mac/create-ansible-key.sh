#!/bin/sh
# create-ansible-key.sh — create the SSH key Ansible uses to log in as 'ansible'.
#
# Runs ON THE MAC (control machine). Creates ~/.ssh/ansible_ed25519 protected by
# a passphrase (you type it; empty is refused), stores the passphrase in the
# macOS Keychain so ansible-playbook runs without prompting, and prints the
# public key to paste into scripts/server/create-ansible-user.sh on the server.
#
# Usage:
#   sh scripts/mac/create-ansible-key.sh                    # server 192.168.178.100
#   sh scripts/mac/create-ansible-key.sh 192.168.178.50     # other server IP

set -eu

SERVER="${1:-192.168.178.100}"
KEY="$HOME/.ssh/ansible_ed25519"
SSH_CONFIG="$HOME/.ssh/config"

die() { echo "error: $*" >&2; exit 1; }

[ ! -e "$KEY" ] || die "$KEY already exists — delete it (and $KEY.pub) first to rotate"

mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

echo "==> Creating $KEY — choose a passphrase when asked (empty is not allowed)"
ssh-keygen -t ed25519 -a 100 -f "$KEY" -C "ansible@$(hostname -s)"

# Refuse an empty passphrase: if the key opens with "" it isn't protected.
if ssh-keygen -y -P "" -f "$KEY" >/dev/null 2>&1; then
    rm -f "$KEY" "$KEY.pub"
    die "empty passphrase — key deleted, run again and set one"
fi

echo "==> Storing the passphrase in the macOS Keychain (type it once more)"
ssh-add --apple-use-keychain "$KEY"

# Let ssh load the passphrase from Keychain automatically (also after reboot).
if ! grep -q "# ansible-key: $SERVER" "$SSH_CONFIG" 2>/dev/null; then
    cat >> "$SSH_CONFIG" <<EOF

# ansible-key: $SERVER (added by scripts/mac/create-ansible-key.sh)
Host $SERVER
  UseKeychain yes
  AddKeysToAgent yes
EOF
    chmod 600 "$SSH_CONFIG"
    echo "==> Added Keychain settings for $SERVER to $SSH_CONFIG"
fi

echo
echo "==> Public key — paste this when create-ansible-user.sh asks for it on the server:"
echo
cat "$KEY.pub"
echo
echo "Then on the server:  sudo sh scripts/server/create-ansible-user.sh"
