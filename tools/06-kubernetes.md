# Kubernetes (k3s)

## What it is (beginner)

**Kubernetes** is the industry-standard system for running and managing **containers** across machines. You describe *what* you want running (in plain YAML files), and Kubernetes makes it true: it starts the containers, restarts them if they crash, and keeps the right number of copies running.

This project uses a specific lightweight distribution called **k3s** — a single, small binary that bundles everything a basic cluster needs: a container runtime (containerd), networking (flannel CNI), and an HTTP ingress (Traefik). It's designed for small, single-node setups exactly like this one.

## What it does here

- Runs all the project's application containers on the one node.
- Schedules and supervises those containers — starting, restarting, and replacing them as needed.
- Exposes running apps to the outside through Traefik (its bundled ingress controller).
- Applies the manifests you give it (`kubectl apply` — see `07-kubectl.md`) and keeps the cluster matching that desired state.

## Key concepts

- **Pod** — the smallest unit Kubernetes runs: one or more tightly-coupled containers sharing a network space.
- **Deployment** — a declaration of *how many* copies of a pod you want, and which image each runs. Kubernetes keeps reality matching this.
- **Service** — a stable name/address inside the cluster that routes to a set of pods.
- **Ingress** — the rule that exposes an app to outside HTTP traffic (here handled by Traefik).
- **Node** — a machine in the cluster. In this single-node setup, there is one: the server itself.
- **Manifest** — a YAML file describing pods, deployments, services, etc. This is "infrastructure as code."

## Beginner's mental model

k3s is the *building manager* for your apps. You hand it a set of instructions (manifests) describing the rooms you want (deployments), who should live in them (images), and how visitors get in (ingress). The manager then hires workers (starts pods), replaces anyone who quits (restarts crashed containers), and keeps the place running to the letter of your instructions — you don't micromanage each container yourself.

## Why this matters here

We deliberately replaced the old faasd function runtime with Kubernetes for a more standard, widely-supported platform. That comes with a real tradeoff on an 8 GB box: the k3s control plane itself uses roughly **300–500 MB** of RAM just sitting there, before any of your apps run (measured on this box: the whole node idles at ~950 Mi). That's a known, accepted cost of using Kubernetes.

> **Note on scale-to-zero:** Kubernetes does **not** scale workloads to zero natively. This project adds it with **KEDA** + its HTTP add-on (see `08-keda.md`) — Knative was rejected as too heavy for 8 GB.
