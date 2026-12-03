# ufw + nftables

## What they are (beginner)

Both are **firewall** tools — they control what network traffic is allowed in and out of the server.

- **ufw** ("Uncomplicated Firewall") — a friendly wrapper around the underlying firewall. Good for simple allow/deny rules.
- **nftables** — the lower-level, more flexible firewall engine. Used here for fine-grained *outbound* (egress) control.

## What they do here

- **Deny all inbound** from the internet (the base "closed" rule).
- Control **outbound/egress** with an allow-list: allow only DNS (`53`), NTP (`123`), HTTPS (`443`), and drop everything else.
- Enforce the "closed and protected" network goal at the host level.

## Key concepts

- **Inbound** — traffic coming *to* the server.
- **Outbound/egress** — traffic the server sends *out*.
- **Allow-list** — explicitly permit a short list, deny everything else (default-deny).

## Why both, not just ufw

Two honest limitations, already noted in `README.md`:

1. **ufw can't filter by domain** — "allow port 443 out" means *all* of 443 is allowed. Accept this rather than building an egress proxy.
2. **ufw's `deny-outgoing` historically conflicted with Kubernetes CNI** — no longer relevant (we dropped K8s), but plain `nftables` rules are used for egress to keep fine control without surprises.

## Beginner's mental model

ufw is the *front-door lock* (who gets in); nftables is the *mailroom routing* (what the server is allowed to send out). Together they make the server a sealed room: nothing unsolicited gets in, and the server only talks to a short allow-list.

## Note

On this box, host-level firewalling is only one layer — see `README.md` "isolation without K8s" for how systemd + unprivileged users add a second layer, since there's no container network (no CNI/NetworkPolicy).
