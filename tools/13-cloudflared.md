# cloudflared (Cloudflare Tunnel)

## What it is (beginner)

`cloudflared` is Cloudflare's **Tunnel** client. It creates a secure, *outbound-only* connection from your server to Cloudflare's network, so apps on your server can be reached over a public domain **without opening any inbound ports** on your home network.

## What it does here

- Lets you expose apps over a public domain (your "external DNS" use case) while keeping the server **closed** — the connection is initiated *outward* to Cloudflare, never accepting incoming connections from the internet.
- Provides TLS and origin protection at Cloudflare's edge.

## Key concepts

- **Tunnel** — the persistent outbound connection to Cloudflare.
- **Outbound-only** — your server reaches *out* to Cloudflare; nothing reaches *in*.
- **Zero inbound ports** — the whole point: no firewall holes for the public.

## Beginner's mental model

Cloudflare Tunnel is a *private courier line* from your server **out** to Cloudflare. Visitors reach Cloudflare over the internet, Cloudflare relays the request **over that pre-established private line** to your server. Your house never opens its door to strangers — it only ever calls out.

## Why this matters here

It satisfies both halves of the security goal at once: "closed and protected" *and* "connect to external DNS if necessary." You can expose an app publicly while keeping the host firewall deny-inbound — the Cloudflare edge takes the internet-facing risk, not your laptop.
