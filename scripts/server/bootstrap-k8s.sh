#!/bin/sh
# bootstrap-k8s.sh — install a single-node Kubernetes cluster (k3s) on the server.
#
# Run ON THE SERVER, as root (via sudo).
#
# k3s is chosen because it's the lightest production Kubernetes distribution,
# purpose-built for single-node / edge. It uses containerd (its own bundled one)
# and flannel CNI by default.
#
# NOTE: on 8 GB RAM, k3s' control plane + CNI will use ~300-500 MB resident.
# This is the accepted cost of "following the industry standard" (Kubernetes).
#
# Usage:
#   sudo sh bootstrap-k8s.sh

set -eu

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

if [ "$(id -u)" -ne 0 ]; then
    echo "error: run via sudo" >&2
    exit 1
fi

log "Install k3s (single node)"
# Official k3s install script; detects x86_64, installs containerd + flannel.
if command -v k3s >/dev/null 2>&1; then
    echo "k3s already installed — skipping"
else
    curl -sfL https://get.k3s.io | sh -
fi

log "Wait for k3s to be ready"
sleep 20
systemctl status k3s --no-pager -n 10 || true

log "Set up kubectl access"
if command -v kubectl >/dev/null 2>&1; then
    echo "kubectl already on PATH"
else
    ln -sf /usr/local/bin/k3s /usr/local/bin/kubectl
    echo "kubectl -> k3s symlink created"
fi
# Make kubeconfig readable by the current sudo user for kubectl.
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
chmod 644 /etc/rancher/k3s/k3s.yaml 2>/dev/null || true

log "Verify cluster"
kubectl get nodes
kubectl get pods -A

log "Done. Kubernetes (k3s) is running."
echo
echo "Quick start:"
echo "  kubectl get nodes                # single node should be 'Ready'"
echo "  kubectl create deployment nginx --image=nginx"
echo "  kubectl expose deployment nginx --port=80 --type=NodePort"
echo
echo "Next (optional, from TASKS.md): install Knative/KEDA for scale-to-zero,"
echo "Ingress (Traefik is bundled), and wire GitHub Actions -> GHCR -> kubectl."
echo
echo "NOTE: k3s bundled Traefik listens on :80/:443; ensure ufw allows those"
echo "for LAN access (sudo ufw allow 80/tcp && sudo ufw allow 443/tcp)."
