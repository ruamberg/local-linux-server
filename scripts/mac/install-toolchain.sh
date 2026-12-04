#!/bin/sh
# install-toolchain.sh — install the control-machine toolchain on macOS.
#
# Runs ON THE MAC (control machine), NOT the server. Installs everything via
# Homebrew (no mise — see tools/03-toolchain.md).
#
# Tools installed:
#   ansible          — host provisioning
#   kubectl          — Kubernetes CLI (talks to k3s on the server)
#   helm             — Kubernetes package manager (KEDA charts)
#   k9s              — terminal UI for the cluster (pods, logs, shells)
#   pgcli            — Postgres client
#   age              — secrets encryption, used by sops
#   sops             — secret rotation/encryption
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
brew install ansible kubectl helm k9s pgcli age sops

log "Verify the toolchain"
echo "ansible:   $(ansible --version 2>/dev/null | sed -n '1p' || echo 'n/a')"
echo "kubectl:   $(kubectl version --client 2>/dev/null | sed -n '1p' || echo 'n/a')"
echo "helm:      $(helm version --short 2>/dev/null || echo 'n/a')"
echo "k9s:       $(k9s version --short 2>/dev/null | sed -n '1s/Version *//p' || echo 'n/a')"
echo "pgcli:     $(pgcli --version 2>/dev/null || echo 'n/a')"
echo "age:       $(age --version 2>/dev/null || echo 'n/a')"
echo "sops:      $(sops --version 2>/dev/null || echo 'n/a')"

log "Done. All tools should now be on PATH (brew links into /opt/homebrew/bin on Apple Silicon)."
