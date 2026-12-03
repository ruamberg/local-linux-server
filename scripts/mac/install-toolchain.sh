#!/bin/sh
# install-toolchain.sh — install the control-machine toolchain on macOS.
#
# Runs ON THE MAC (control machine), NOT the server. Installs everything via
# Homebrew and pipx (no mise — see note at bottom).
#
# Tools installed:
#   ansible          — host provisioning (brew)
#   pgcli            — Postgres client (brew)
#   faas-cli         — faasd deploy/tune CLI (brew)
#   age              — secrets encryption, used by sops (brew)
#   sops             — secret rotation/encryption (brew)
#
# Prerequisites: Homebrew (https://brew.sh).
#
# Usage:
#   sh install-toolchain.sh

set -eu

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

command -v brew >/dev/null 2>&1 || {
    echo "error: Homebrew not found. Install it first: https://brew.sh" >&2
    exit 1
}

log "Install all toolchain tools via Homebrew"
brew install ansible pgcli faas-cli age sops

log "Verify the toolchain"
echo "ansible:   $(ansible --version 2>/dev/null | sed -n '1p' || echo 'n/a')"
echo "pgcli:     $(pgcli --version 2>/dev/null || echo 'n/a')"
echo "faas-cli:  $(faas-cli version 2>/dev/null || echo 'n/a')"
echo "age:       $(age --version 2>/dev/null || echo 'n/a')"
echo "sops:      $(sops --version 2>/dev/null || echo 'n/a')"

log "Done. All tools should now be on PATH (brew links into /opt/homebrew/bin on Apple Silicon)."
