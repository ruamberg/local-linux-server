# Traefik

## What it is (beginner)

Traefik is a **Kubernetes Ingress controller** — it routes incoming web traffic to the right service inside the cluster. It's **bundled with k3s**, so it's already installed with no extra step.

## What it does here

- Acts as the cluster's entry point ("front door") for HTTP/HTTPS traffic to your workloads.
- Reads `Ingress` resources and routes by hostname/path to the right Service.
- Listens on ports **80** (HTTP) and **443** (HTTPS).

## Key concepts

- **Ingress** — a Kubernetes manifest that says "for host X, route to Service Y."
- **Ingress controller** — the program (Traefik) that actually implements those routes.

## Beginner's mental model

Traefik is the *receptionist* at the building entrance: it greets visitors, checks where they belong, and sends them to the right office (Service) — so the offices don't each run their own door.

## Why this matters here

k3s ships Traefik as its default ingress, so there's **nothing to install** — it replaced the earlier idea of a separate Caddy. Configure `Ingress` resources and Traefik handles routing + TLS.

## Note

This was previously **Caddy** in an earlier (pre-Kubernetes) design. Since moving to k3s, Traefik is the bundled, idiomatic choice — no separate reverse proxy needed.
