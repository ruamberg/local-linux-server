# linux-server

Transform a MacBook Pro 13" 2017 (A1708, 8GB RAM / 128GB SSD) into a local Linux server running a single-node **Kubernetes (k3s)** cluster, a Postgres database, Git-driven CI/CD, and a locked-down local network with optional public exposure via Cloudflare Tunnel.

This repo is the **single source of truth** for the server: shell scripts, Ansible playbooks, and everything else deployed to the box.

> **Keep docs in sync:** whenever you change a technology/architecture decision in this README (or in `GOALS.md` / `TASKS.md`), update the corresponding docs under `tools/` too — add/edit/remove the relevant `tools/*.md` file, and reflect the change in `tools/TOOLS.md` and `tools/INTRO.md` if the reading order or connections shift.

> **Hardware note:** this is a **2017** (A1708) model, which has **no Apple T2 chip** — the T2 launched in 2018. The SSD is a standard (removable) NVMe drive visible to stock Linux, and there is no Touch Bar. A **plain, unmodified Ubuntu Server** installs directly; no t2linux kernel or Secure Boot dance is needed.

---

## Goals

- Linux-based server (current OS is macOS; we install a Linux distro).
- **Kubernetes (k3s)** for application deployments (industry-standard orchestration).
- **Postgres** for application data **and** logs/metrics storage.
- **CI/CD** that reacts to Git pushes and deploys automatically.
- **Network hardening**: a closed, protected local network, with optional public exposure of apps via **Cloudflare Tunnel**.

> **Architecture note:** the project explored **faasd** (OpenFaaS's container-native runtime) for scale-to-zero functions, but abandoned it after repeated instability on this host (dead installer, CNI flapping). The final decision is **Kubernetes (k3s) + KEDA**: k3s for industry-standard orchestration (accepting the ~300–500 MB control-plane RAM cost), and **KEDA** to scale workloads to **zero** when idle — so "functions, not always-on containers" is still achieved, the Kubernetes-native way. (Knative was rejected: its ~6 GB single-node requirement doesn't fit 8 GB.)

## Constraints & reality check

| Resource | Capacity | Implication |
|----------|----------|-------------|
| RAM | 8 GB | k3s control plane (~300-500 MB) + Postgres + Vector must fit; CI runs on GitHub; no heavy observability |
| Storage | 128 GB SSD | `local` storage only; thin images, aggressive log rotation, no replicas |
| Hardware | No T2 (2017) | Standard NVMe SSD + stock Linux OK; Broadcom Wi-Fi may need firmware; no Touch Bar |
| Network | Home/LAN | No inbound from internet (ufw inbound-only); optional CF Tunnel for public apps |

> **8 GB is the binding constraint.** Kubernetes' control plane is a real, resident RAM cost that faasd would have avoided — but it's been accepted deliberately in favor of industry-standard tooling.

---

## Technology decisions

| Concern | Choice | Why |
|---------|--------|-----|
| OS | **Ubuntu Server LTS (24.04)** (stock, unmodified) | No T2 → plain install works out of the box |
| Host provisioning | **cloud-init/autoinstall + Ansible** | Native users/ufw/packages handling; no provider hacks |
| Toolchain install | **Homebrew** (`scripts/mac/install-toolchain.sh`) | One script installs ansible, kubectl, helm, pgcli, age, sops on the control machine |
| Kubernetes | **k3s** (single node) | Lightest production K8s; bundles containerd + flannel CNI + Traefik ingress |
| Scale-to-zero | **KEDA** (+ HTTP add-on) | Scales Deployments to 0 on idle, back up on HTTP — "functions" that don't waste RAM |
| Postgres | **bare `postgres` via systemd** | Simplest, smallest, most controllable on one box (CNPG operator optional later) |
| Logs/metrics shipping | **Vector** → Postgres | Shipper for the "logs/metrics in Postgres" goal |
| Git + CI | **GitHub + GitHub Actions** | External Git hosting + hosted CI that triggers on push; nothing self-hosted to run |
| Container builds | **GitHub Actions** (hosted) | Images are built on GitHub's runners and pushed to GHCR — no local builder needed |
| Ingress / routing | **Traefik** (bundled with k3s) | Native K8s ingress; no separate Caddy |
| Public exposure | **Cloudflare Tunnel** (`cloudflared`) | Public domain exposure with zero inbound ports; CF origin protection |
| Container registry | **GitHub Container Registry (GHCR)** | External registry; k3s/containerd pull images from it |
| Deploy trigger | **server pulls from GitHub**: `deployer.timer` runs `git pull` + `kubectl apply -R -f k8s/apps` every 2 min | GitHub can't reach a closed box, and the repo is public (no self-hosted runner), so the server reaches out to deploy |
| Observability | **Only if RAM allows** — otherwise `journalctl` + `kubectl logs` + Postgres metrics | Keep 8 GB free for workloads |
| Backup | **restic** → spare USB disk / offsite | Real DR, off-box — optional, set up at the end |
| Storage | **local-path-provisioner** (k3s default) + local disk | No distributed storage on a single disk |

**Not chosen (name them):** faasd/OpenFaaS (abandoned — unstable here), Knative (6 GB+ single-node requirement too heavy for 8 GB), Flux/GitOps (opting for plain `kubectl apply`), service mesh, MetalLB, distributed storage.

---

## Why Kubernetes (k3s)

The goal is to **follow the industry standard for application orchestration**. On a single 8 GB node the honest costs are:

- **k3s control plane** (~300–500 MB resident) — API server, controller manager, scheduler, plus flannel CNI. This is the price of a real Kubernetes API; it's accepted deliberately.
- **k3s bundles** containerd (runtime) + flannel (CNI) + **Traefik** (ingress) into one binary, so there's less to assemble than upstream K8s.
- **Containerd** is k3s's own runtime — no separate Docker/containerd install to fight.

> **Why not faasd:** faasd (OpenFaaS container-native) was the original lean choice and was tried first, but proved **unstable on this specific host** — a dead installer URL, containerd "text file busy", and persistent CNI/network flapping (LAN connections intermittently timing out with a silent journal). After many failed attempts with zero functions deployed, the decision was made to **abandon faasd and use Kubernetes** instead. See `MEMORY.md` §5b for the full record.

**Trade-off (stated):** you gain the Kubernetes API/ecosystem (`kubectl`, Helm, standard manifests, industry familiarity), at the cost of a permanent ~300–500 MB control-plane footprint — the very thing faasd was meant to avoid. That RAM cost is now an *accepted* tradeoff for industry-standard tooling.

**Scale-to-zero:** Kubernetes does **not** scale workloads to zero natively. **KEDA** (+ its HTTP add-on) adds this — a `Deployment` scales to 0 replicas when idle and back up on HTTP traffic. This is how the project reconciles "functions (not bare containers)" with "don't waste RAM when idle" on Kubernetes. (Knative would be the purist function platform, but its 6 GB+ single-node requirement doesn't fit 8 GB.)

**Language recommendation (small images / low idle memory):** **Go** first (static binary, small image), **Node.js** second. Avoid JVM — baseline ~200 MB+ per pod is wasteful on 8 GB.

---

## Logs & metrics in Postgres — how it actually works

GOALS says Postgres holds "logs/metrics". This needs a **shipper** and a **schema/retention** policy, not just a database:

- **Vector** tailing `journald`/k3s pod logs and scraping metrics → **Postgres**.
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
        │  Host firewall      │  ufw: deny inbound (no nft egress chains — clash with CNI)
        └────────┬────────────┘
                 │
     trusted LAN ◄── SSH (22), Traefik (80/443)
                 │
        ┌────────┴──────────────────┐   ┌──────────────────────┐
        │  k3s (Kubernetes)        │   │  host (systemd)      │
        │   ├─ API server          │   │   ├─ Postgres        │
        │   ├─ containerd (runtime)│   │   ├─ Vector          │
        │   ├─ flannel CNI         │──►│   └─ cloudflared     │
        │   ├─ Traefik ingress     │   └──────────────────────┘
        │   ├─ KEDA (scale-to-0)   │   pods reach Postgres via
        │   └─ workloads/pods      │   ufw allow 10.42.0.0/16
        └──────────────────────────┘
     (isolation: K8s NetworkPolicy + systemd for host services)
```

Key points:

- **ufw cannot filter by domain.** "allow 443 out" = allow all of 443. Accept that rather than over-engineering an egress proxy.
- **ufw must allow k3s' own ranges** (`10.42.0.0/16` pods, `10.43.0.0/16` services) — otherwise deny-incoming blocks pod → host traffic. The k3s API (6443) is LAN-only.
- **k3s uses its own CNI (flannel) + iptables.** Avoid adding custom nftables egress chains — they clash with k3s's networking (this exact clash broke apt/git/faasd earlier). Keep the firewall to ufw inbound-only.
- **In-cluster isolation via K8s NetworkPolicy;** host services (Postgres, Vector) run under systemd with unprivileged users.
- **Admin access is LAN-only** (SSH). No VPN/Tailscale — the only tunnel is Cloudflare, for *public* app exposure (deferred to the end).
- **External DNS:** upstream resolvers stay internal; public apps go out **via Cloudflare Tunnel** (no inbound ports).
- **Sequencing:** Cloudflare Tunnel is added **last**, after apps run over the local IP (see `TASKS.md`).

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
├── k8s/                 # Kubernetes manifests (Deployments, Services, Ingress)
├── scripts/
│   ├── mac/             # control-machine scripts (install-toolchain, create-ansible-key)
│   └── server/          # server scripts (create-ansible-user, install-keda, brightness, battery, enable-services)
└── docs/                # runbooks, decisions
```

---

## Getting started

> Work-in-progress. See `TASKS.md` for the implementation order.

```sh
# 0. (No T2 hardware gate — this is a 2017 model; plain Ubuntu installs directly.)

# 1. Install toolchain (on your control machine)
sh scripts/mac/install-toolchain.sh

# 2. Ansible's own SSH key (Mac), then the 'ansible' user (server) — paste the printed key
sh scripts/mac/create-ansible-key.sh
sudo sh scripts/server/create-ansible-user.sh

# 3. Provision the host + install Kubernetes (k3s) — Ansible, from the Mac
ansible-playbook -i ansible/hosts.yml ansible/site.yml

# 4. Install KEDA (scale-to-zero functions)
sudo sh scripts/server/install-keda.sh

# 4. Deploy a scale-to-zero function
kubectl apply -f k8s/myapp.yaml          # Deployment + Service
kubectl apply -f k8s/myapp-scaledobject.yaml
```

## License

[MIT](LICENSE) — see `LICENSE` for the full text. You're free to use, modify, and distribute this project.

> Note: this MIT license covers **this repo's own** files (docs, scripts, playbooks). Third-party tools it deploys (k3s, containerd, Traefik, Postgres, etc.) carry their own licenses.
