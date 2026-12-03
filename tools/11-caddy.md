# Caddy

## What it is (beginner)

Caddy is a **reverse proxy** and **web server**. It sits in front of your services, receives incoming web requests, and forwards them to the right back-end service. Its headline feature: it **automates HTTPS** (TLS certificates) with Let's Encrypt.

## What it does here

- Acts as the single entry point ("front door") for web traffic to faasd.
- Terminates TLS so traffic is encrypted (when the public domain via Cloudflare Tunnel is in play).
- Routes requests to the correct service by hostname/path.

## Key concepts

- **Reverse proxy** — an intermediary that forwards client requests to back-end services.
- **TLS/HTTPS** — the encryption that makes traffic private.
- **Let's Encrypt** — a free certificate authority; Caddy obtains and renews certs automatically.

## Beginner's mental model

Caddy is the *receptionist* at the building entrance: it greets visitors over a secure line, checks where they belong, and sends them to the right office (faasd) — handling all the ID-checking (TLS) so the offices don't have to.

## Why this matters here

Instead of configuring TLS and routing by hand for every service, Caddy centralizes it. Combined with Cloudflare Tunnel (see `cloudflared.md`), it's how apps become reachable — securely and with zero open inbound ports.
