# linux-server

Transform a MacBook Pro 13" 2017 (A1708, 8GB RAM / 128GB SSD) into a local Linux server for running self-hosted **functions** (scale-to-zero, minimal idle memory), a Postgres database, Git-driven CI/CD, and a locked-down local network with optional public exposure via Cloudflare Tunnel.

This repo is the **single source of truth** for the server: shell scripts, Ansible playbooks, and everything else deployed to the box.

> **Keep docs in sync:** whenever you change a technology/architecture decision in this README (or in `GOALS.md` / `TASKS.md`), update the corresponding docs under `tools/` too — add/edit/remove the relevant `tools/*.md` file, and reflect the change in `tools/TOOLS.md` and `tools/INTRO.md` if the reading order or connections shift.

> **Hardware note:** this is a **2017** (A1708) model, which has **no Apple T2 chip** — the T2 launched in 2018. The SSD is a standard (removable) NVMe drive visible to stock Linux, and there is no Touch Bar. A **plain, unmodified Ubuntu Server** installs directly; no t2linux kernel or Secure Boot dance is needed.

---

## Goals

- Linux-based server (current OS is macOS; we install a Linux distro).
- **Functions** that **scale to zero** to avoid idle memory allocation (via **faasd**).
- **Postgres** for application data **and** logs/metrics storage.
- **CI/CD** that reacts to Git pushes and deploys automatically.
- **Network hardening**: a closed, protected local network, with optional public exposure of apps via **Cloudflare Tunnel**.

> **Architecture note — Kubernetes dropped (amends GOALS):** GOALS originally specified a "Kubernetes Server". After evaluation, **faasd** (OpenFaaS's container-native runtime, running directly on containerd — *no Kubernetes*) was chosen instead, because on an 8 GB single node the K8s control plane + scale-to-zero add-ons cost more RAM than they save. faasd delivers the same function scale-to-zero goal in a single Go binary. See "Why faasd, not Kubernetes" below.

## Constraints & reality check

| Resource | Capacity | Implication |
|----------|----------|-------------|
| RAM | 8 GB | faasd + Postgres must fit (CI runs on GitHub, not on-box); no heavy observability stack |
| Storage | 128 GB SSD | `local` storage only; thin images, aggressive log rotation, no replicas |
| Hardware | No T2 (2017) | Standard NVMe SSD + stock Linux OK; Broadcom Wi-Fi may need firmware; no Touch Bar |
| Network | Home/LAN | No inbound from internet; egress allow-list; optional CF Tunnel for public apps |

> **8 GB is the binding constraint,** and faasd (no K8s) is exactly what frees most of it.

---

## Technology decisions

| Concern | Choice | Why |
|---------|--------|-----|
| OS | **Ubuntu Server LTS (24.04)** (stock, unmodified) | No T2 → plain install works out of the box |
| Host provisioning | **cloud-init/autoinstall + Ansible** | Native users/ufw/packages handling; no provider hacks |
| Toolchain install | **Homebrew + pipx** (`scripts/mac/install-toolchain.sh`) | One script installs ansible, pgcli, faas-cli, age, sops on the control machine |
| Functions | **faasd** (OpenFaaS container-native) | Single Go binary on containerd; real scale-to-zero; leaner than any K8s option on 8 GB |
| Postgres | **bare `postgres` via systemd** | No CNPG operator (that required K8s); simplest, smallest, most controllable on one box |
| Logs/metrics shipping | **Vector** → Postgres | Shipper for the "logs/metrics in Postgres" goal |
| Git + CI | **GitHub + GitHub Actions** | External Git hosting + hosted CI that triggers on push; nothing self-hosted to run |
| Container builds | **GitHub Actions** (hosted) | Images are built on GitHub's runners and pushed to GHCR — no local builder needed |
| Ingress / routing | **Caddy** (fronting faasd) | Native TLS (Let's Encrypt), simple reverse proxy — added after local testing |
| Public exposure | **Cloudflare Tunnel** (`cloudflared`) | Public domain exposure with zero inbound ports; CF origin protection |
| Container registry | **GitHub Container Registry (GHCR)** | External registry; faasd/containerd pull images from it |
| Deploy trigger | **server pulls from GitHub** (webhook/`faas-cli` via outbound) | GitHub can't reach a closed box, so the server reaches out to deploy |
| Observability | **Only if RAM allows** — otherwise `journalctl` + faasd/Postgres metrics | Keep 8 GB free for functions |
| Backup | **restic** → spare USB disk / offsite | Real DR, off-box — optional, set up at the end |
| Storage | **containerd + local disk** | No distributed storage on a single disk |

**Not chosen (name them):** Kubernetes/k3s/Flux/KEDA/CNPG (see rationale below), OpenFaaS CE/pro (licensing + forced internet + bundled Prometheus/NATS), Fission/OpenWhisk, distributed storage, service mesh, MetalLB.

---

## Why faasd, not Kubernetes

The memory goal is **releasing RAM between requests**. On a single 8 GB node, a full Kubernetes stack works *against* that goal:

- **k3s + Flux + KEDA (or any K8s function layer)** has a permanent control-plane cost (API server, controllers, operator, HTTP add-on) that is resident 24/7 — RAM you'll never get back.
- **OpenFaaS CE on K8s** is ruled out on its own terms: "personal use only / 60-day commercial limit", **requires full internet access at all times**, bundles NATS + Prometheus, and gates scale-to-zero behind Pro/Edge.
- **faasd** is a single Go binary running functions directly on **containerd**, with real scale-to-zero and a tiny footprint. It is the *actually* lean choice, and it still gives you functions + scale-to-zero — just without Kubernetes.

> **Licensing note (accurate, not open-source):** faasd CE is **not** MIT/Apache. Only third-party *contributions* are MIT; OpenFaaS Ltd's own code is under a **personal-use EULA** (see the `faasd` `EULA.md`). Section 2.2 permits use "by an individual for personal, non-commercial projects" — which this homelab is. It is source-available but **not OSI open source**, with no warranty/support and no redistribution. Fine for this project; do not treat it as freely forkable.
>
> **Capacity limit:** faasd CE supports **up to 15 functions** and requires a stable internet connection. More than 15 → faasd-pro (paid). This homelab is well under that ceiling, but it's a hard limit to know about.

**Trade-off (stated):** you lose the Kubernetes API/ecosystem (no `kubectl`, no Helm, no GitOps operators). For a one-box homelab sized to 8 GB, this is the right trade; deployments are driven by GitHub Actions + `faas-cli` instead of Flux.

**Language recommendation (low idle memory / fast cold-start):** **Go** first (static binary, ms start), **Node.js** second. Avoid JVM — baseline ~200 MB+ breaks the budget.

---

## Logs & metrics in Postgres — how it actually works

GOALS says Postgres holds "logs/metrics". This needs a **shipper** and a **schema/retention** policy, not just a database:

- **Vector** tailing `journald`/faasd function logs and scraping metrics → **Postgres**.
- Partitioning (or **TimescaleDB** extension) for high-volume log tables.
- Explicit **retention** (drop old partitions/WAL) so the 128 GB disk never fills.

> Plain Postgres is a poor fit for unbounded, high-write logs without partitioning + retention. This is a deliberate compromise to satisfy GOALS; if log volume grows, revisit.

---

## Network model (security-first)

Behind home NAT there is already no public inbound, so the real threats are **other LAN devices** and **compromised containers** — not the open internet.

```
             Internet
                 │
        Cloudflare Tunnel (outbound-only, no open ports)
                 │
                 ▼
          ┌──────────────┐
          │  cloudflared │   public app exposure, TLS at origin
          └──────────────┘
                 │
        ┌────────┴─────────────┐
        │  Host firewall      │  ufw: deny inbound; nftables egress allow-list
        └────────┬────────────┘
                 │
     trusted LAN ◄── SSH (22), Caddy (80/443)
                 │
        ┌────────┴──────────────────┐
        │  faasd (containerd)      │
        │   ├─ faasd gateway       │
        │   ├─ functions (scale-0) │
        │   ├─ Caddy               │
        │   ├─ Postgres (systemd)  │
        │   ├─ Vector              │
        │   └─ cloudflared         │
        └──────────────────────────┘
     (no CNI/NetworkPolicy — isolation is host-level: systemd + container perms)
```

Key points:

- **ufw cannot filter by domain.** "allow 443 out" = allow all of 443. Accept that rather than over-engineering an egress proxy.
- **No CNI to conflict with,** so `ufw deny-outgoing` + nftables is safe here (unlike with k3s). Use it, but layer on process/container isolation.
- **Isolation without K8s:** run faasd/Vector/etc. as separate systemd units with their own users and container sandboxing; give each only the network egress it needs.
- **Admin access is LAN-only** (SSH over the local network). No VPN/Tailscale — the only tunnel is Cloudflare, for *public* app exposure (deferred to the end).
- **External DNS:** upstream resolvers stay internal; public apps go out **via Cloudflare Tunnel** (no inbound ports).
- **Sequencing:** Caddy and cloudflared are added **last**, after apps run over the local IP (see `TASKS.md`).

---

## Repository layout (planned)

```
.
├── README.md            # this file
├── GOALS.md             # project goals
├── TASKS.md             # step-by-step implementation plan
├── UBUNTU-INSTALL.md    # standalone Ubuntu install guide
├── ansible/             # host provisioning (users, ufw, packages, services)
├── tools/               # beginner docs + TOOLS.md + INTRO.md (one file per tool)
├── faasd/               # faasd deploy manifests / function configs (stack.yml)
├── functions/           # function source + build configs (Go/Node)
├── scripts/
│   ├── mac/             # control-machine scripts (install-toolchain.sh)
│   └── server/          # server scripts (bootstrap, brightness, battery, enable-services)
└── docs/                # runbooks, decisions
```

---

## Getting started

> Work-in-progress. See `TASKS.md` for the implementation order.

```sh
# 0. (No T2 hardware gate — this is a 2017 model; plain Ubuntu installs directly.)

# 1. Install toolchain (on your control machine)
sh scripts/mac/install-toolchain.sh

# 2. Provision the host (Ansible)
ansible-playbook -i hosts.yml ansible/site.yml

# 3. Deploy functions
faas-cli up -f faasd/stack.yml
```

## License

[MIT](LICENSE) — see `LICENSE` for the full text. You're free to use, modify, and distribute this project.

> Note: the OpenFaaS **faasd** runtime this project deploys is *not* MIT — it's under OpenFaaS Ltd's personal-use EULA (see `tools/06-faasd.md`). This license covers **this repo's own** files (docs, scripts, playbooks), not the third-party tools it references.
