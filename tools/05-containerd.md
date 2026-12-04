# containerd

## What it is (beginner)

`containerd` is a **container runtime** — the low-level engine that actually runs containers (isolated, packaged applications) on Linux. It pulls container *images* (downloadable snapshots of an app + its dependencies) and runs them as isolated processes.

You may have heard of **Docker**. Under the hood, modern Docker *uses* containerd. Here we don't install Docker separately — instead we use the copy of containerd that **k3s bundles and manages for us** (see `06-kubernetes.md`).

## What it does here

- Runs the **containers** that k3s schedules onto the node (each Kubernetes workload = containers managed by containerd).
- Pulls container images from the container registry (see `11-github-actions.md`) when a Deployment asks for them.

## Key concepts

- **Image** — a frozen snapshot of an app and everything it needs. Built by GitHub Actions (see `11-github-actions.md`), stored in GHCR.
- **Container** — a *running* copy of an image, isolated from the host and other containers.
- **OCI** — the open standard format for these images.
- **Runtime** — the component k3s hands a container spec to, so it can actually start and stop the process.

## Beginner's mental model

`containerd` is the *engine* that turns images into running, isolated apps. k3s is the *conductor* telling the engine which apps to start and stop (and where, and how many). You never talk to containerd directly — k3s does, through `kubectl` commands you issue (see `07-kubectl.md`).

## Why this matters here

On an 8 GB box, avoiding a separate Docker daemon/UI layer saves memory. containerd is already what k3s ships with, so we inherit a battle-tested runtime "for free" — no extra install, no extra process, just the minimum needed to run containers.
