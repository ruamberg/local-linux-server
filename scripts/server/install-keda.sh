#!/bin/sh
# install-keda.sh — install KEDA (scale-to-zero autoscaler) on the k3s cluster.
#
# KEDA is the CNCF event-driven autoscaler. It scales Deployments to ZERO
# replicas when idle and back up on traffic — the "functions don't waste RAM
# when not called" goal, on top of Kubernetes.
#
# This script installs:
#   - KEDA core (the autoscaler + metrics server)
#   - KEDA HTTP add-on (enables scale-to-zero for HTTP requests via ScaledObject)
#
# Runs ON THE SERVER (where k3s/kubectl/helm live), as root or via sudo.
#
# Prerequisites: k3s running (Ansible k3s role), helm installed.
#
# Usage:
#   sudo sh install-keda.sh

set -eu

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

if [ "$(id -u)" -ne 0 ]; then
    echo "error: run via sudo" >&2
    exit 1
fi

# helm (unlike k3s' kubectl) doesn't find the k3s kubeconfig on its own; under
# sudo it would look for /root/.kube/config and fail with "cluster unreachable".
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

command -v kubectl >/dev/null 2>&1 || command -v k3s >/dev/null 2>&1 || {
    echo "error: kubectl/k3s not found — is k3s installed?" >&2
    exit 1
}

log "Install helm (needed for the KEDA charts)"
if command -v helm >/dev/null 2>&1; then
    echo "helm already installed"
else
    curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

log "Add the KEDA Helm repo"
helm repo add kedacore https://kedacore.github.io/charts
helm repo update

log "Install KEDA core"
helm upgrade --install keda kedacore/keda \
    --namespace keda --create-namespace

log "Install KEDA HTTP add-on (scale-to-zero for HTTP)"
helm upgrade --install http-add-on kedacore/keda-add-ons-http \
    --namespace keda --create-namespace

log "Verify KEDA is running"
kubectl get pods -n keda

log "Done."
echo
echo "How to use (scale a Deployment to zero on no traffic):"
echo "  kubectl apply -f your-app.yaml          # a normal Deployment + Service"
echo "  kubectl apply -f your-httpscaledobject.yaml"
echo
echo "Example HTTPScaledObject (scales the 'myapp' Deployment to 0 when idle):"
cat << 'EOF'
apiVersion: http.keda.sh/v1alpha1
kind: HTTPScaledObject
metadata:
  name: myapp
spec:
  hosts: ["myapp.example.com"]
  scaleTargetRef:
    name: myapp
    kind: Deployment
    apiVersion: apps/v1
    service: myapp
    port: 80
  replicas:
    min: 0
    max: 3
EOF
echo
echo "IMPORTANT: route the Traefik Ingress to the KEDA interceptor"
echo "(service keda-add-ons-http-interceptor-proxy, namespace keda, port 8080),"
echo "NOT to your app's Service — otherwise a scaled-to-zero app never wakes up."
echo "See TASKS.md Phase 4b."
