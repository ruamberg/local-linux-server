# ufw

## What it is (beginner)

ufw ("Uncomplicated Firewall") is a friendly front-end to the Linux kernel firewall. It controls which network traffic is allowed **into** the server.

## What it does here

- **Deny all inbound** by default (the base "closed" rule).
- Allow only: **SSH** (22), **Traefik** (80/443), the **k3s API** (6443, LAN only), and k3s' own **pod/service ranges** (`10.42.0.0/16`, `10.43.0.0/16`).
- **Outbound is left open.** Configured by the Ansible `network` role.

## Key concepts

- **Inbound** — traffic coming *to* the server.
- **Outbound/egress** — traffic the server sends *out*.
- **Default-deny** — block everything, then explicitly allow a short list.

## Why inbound-only (no egress allow-list)

1. **A custom nftables egress allow-list clashes with k3s.** k3s (flannel CNI) writes its own iptables rules; extra egress chains broke apt/git/networking during the install. So outbound stays open.
2. **ufw can't filter by domain** — "allow 443 out" means *all* of 443. Not worth an egress proxy on a home LAN.
3. **k3s needs its ranges allowed.** With deny-incoming, pods (`10.42/16`) and services (`10.43/16`) count as "incoming" to the host. Without those rules, pod → host traffic (e.g. pods → Postgres) silently fails.

## Beginner's mental model

ufw is the *front-door lock*: nothing unsolicited gets in except through a short list of named doors. Inside the house, Kubernetes NetworkPolicy and systemd's unprivileged service users are the second layer.

## Key commands

```sh
sudo ufw status verbose     # current rules + defaults
sudo ufw status numbered    # rules with numbers (to delete one)
sudo ufw delete <n>         # remove rule n
```
