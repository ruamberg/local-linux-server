# containerd

## What it is (beginner)

`containerd` is a **container runtime** — the low-level engine that actually runs containers (isolated, packaged applications) on Linux. It pulls container *images* (downloadable snapshots of an app + its dependencies) and runs them as isolated processes.

You may have heard of **Docker**. Under the hood, modern Docker *uses* containerd. Here we skip Docker's extra layer and use containerd directly, because it's smaller and simpler.

## What it does here

- Runs the **functions** that faasd manages (each function = a container).
- Pulls function images from the container registry (see `10-github-actions.md`).

## Key concepts

- **Image** — a frozen snapshot of an app and everything it needs. Built by GitHub Actions (see `10-github-actions.md`), stored in GHCR.
- **Container** — a *running* copy of an image, isolated from the host and other containers.
- **OCI** — the open standard format for these images.

## Beginner's mental model

`containerd` is the *engine* that turns images into running, isolated apps. faasd is the *driver* telling the engine which apps to start and stop. You never talk to containerd directly — faasd does.

## Why this matters here

On an 8 GB box, avoiding Docker's extra daemon/UI layers saves memory. containerd gives exactly the "run a container" capability we need with the smallest footprint — and it's what faasd is built to use. No Kubernetes required.
