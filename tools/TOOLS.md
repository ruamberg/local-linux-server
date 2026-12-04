# TOOLS.md — A Guided Tour (for beginners)

Welcome. If you're new to this project — or new to servers altogether — you're in the right place. This page is a *teacher*, not a reference. We'll walk through **why** the project uses the tools it does, and **how they all fit together**, one simple idea at a time.

> There's a one-file explanation of each tool in the `tools/` folder (numbered 01–15). This page is the story that ties them together. Read this first.

---

## Let's start with the problem

You have an old MacBook (a 2017, 8 GB RAM, tiny 128 GB disk). You want to turn it into a **home server** that can:

1. Run your apps,
2. Not waste memory when apps are idle,
3. Store data safely,
4. Build and deploy automatically when you push code,
5. Stay **closed and protected** on your home network — while still letting you (and maybe some public apps) reach it.

That's a lot. But notice the hardest constraint hiding in the middle: **8 GB of RAM is tiny.** Nearly every decision below flows from that one fact.

---

## Decision 1 — The foundation: Ubuntu Server + systemd

**What we chose:** Ubuntu Server 24.04 LTS, with `systemd` managing the services.

**Why, in plain words:** Every server needs an operating system, and every OS needs a way to keep programs running. Ubuntu Server is a free, boring, reliable Linux — and "boring" is a compliment for a machine that must run 24/7. `systemd` is the built-in manager that starts your services on boot and restarts them if they crash. No fancy orchestrator needed.

**The beginner takeaway:** think of Ubuntu as the *house*, and `systemd` as the *power strip with auto-restart*. Everything else is an appliance plugged into it.

> **A note for the curious:** this machine is a 2017 model, so it has **no special Apple chip** to fight with. Plain Ubuntu installs directly — no hacks. That's why the install guide (`UBUNTU-INSTALL.md`) is short and friendly.

---

## Decision 2 — Kubernetes, the light edition. Here's the honest reason.

This is the most important decision in the whole project, so let's be straight about it.

The original goal said "functions that scale to zero" — an app that uses *zero* RAM when idle. That's a lovely idea, but it isn't how standard Kubernetes works. And standard Kubernetes is a *big* program that permanently holds RAM just to run itself (the "control plane"). On a normal server with 16–32 GB, that's fine; on **8 GB** it matters.

**So we chose k3s** — a *single-node* build of Kubernetes, bundled from one small binary, that keeps the full Kubernetes experience while trimming the overhead of a heavyweight cluster. The accepted tradeoff is that the control plane still costs roughly **300–500 MB** of RAM on this box, even when your apps are idle.

**The beginner takeaway:** we get Kubernetes' *power and ecosystem* via k3s (the lightest honest way), and we bolt scale-to-zero back on with **KEDA** — so we don't actually lose the "idle = zero RAM" goal, we just get it the Kubernetes-native way.

> Read `06-kubernetes.md` (k3s) and `08-keda.md` (scale-to-zero) together — they're the heart of the project.

---

## Decision 3 — Running workloads: k3s + containerd

**What we chose:** k3s talks to `containerd` to actually run each workload as a container.

**Why, in plain words:**
- `containerd` = the **engine** that runs containers. (You may have heard of Docker — modern Docker *uses* containerd underneath. k3s bundles its own containerd, so there's nothing extra to install.)
- k3s = the **driver** that schedules containers onto the node and keeps the requested number running (restarting them if they crash).

**The beginner takeaway:** every app is a small package. k3s keeps it running and replaces it automatically if it dies — the "self-healing" a container orchestrator gives us for free.

---

## Decision 4 — Storing data: Postgres + Vector

**What we chose:** Postgres (a database) stores two things: your *app data*, and your *logs/metrics*. Vector ("the shipper") carries logs and metrics into Postgres.

**Why, in plain words:**
- Your apps need somewhere durable to keep their data → **Postgres**, the reliable standard.
- The goal also says "logs and metrics in Postgres." But logs don't magically move themselves — something has to *carry* them there. That carrier is **Vector**, a tiny tool that reads logs and writes them into the database.

**The beginner takeaway:** Postgres is the *filing cabinet*; Vector is the *courier* that files the mail. Together they satisfy one requirement with two cooperating tools.

> One honest caveat: Postgres isn't *designed* for enormous log volumes. We add "partitioning + retention" (splitting tables by time and auto-deleting old rows) so the tiny 128 GB disk never fills up. Read `09-postgres.md` and `10-vector.md` for the details.

---

## Decision 5 — Build & deploy automatically: GitHub + Actions + GHCR

**What we chose:** GitHub (hosted Git) plus GitHub Actions (hosted CI) plus GitHub Container Registry (GHCR, the image store).

**Why, in plain words:** you wanted "deploy automatically when I push code." Here's the chain:

1. You `git push` to **GitHub**.
2. GitHub triggers **Actions**, which builds your code on GitHub's machines (nothing runs on your 8 GB box).
3. The built "image" is stored in **GHCR**.
4. Your server **pulls** the new image and uses `kubectl apply` to deploy it into k3s.

**The beginner takeaway:** GitHub is the *off-site factory*. Push code → it builds → the server collects the result and deploys it. The clever bit: because your server is "closed," it reaches **out** to GitHub — GitHub never reaches **in**.

> `kubectl` (`07-kubectl.md`) is the remote control that puts the pulled image to work — the server does `kubectl apply` to declare what it wants, and k3s makes it so. That pull-then-apply is how code actually lands on the server.

---

## Decision 6 — Reachable but safe: Traefik + Cloudflare Tunnel + firewall

This is where the "closed and protected" goal lives, and it has a few cooperating pieces. Let's untangle them, because they do **different** jobs and beginners often confuse them.

**a) Traefik — the front door (with HTTPS).**
Traefik is a *reverse proxy*: it receives web requests and forwards them to the right app, automatically handling encryption (HTTPS). It's bundled with k3s as its built-in ingress controller, so there's one clean entry point for everything.

**b) Cloudflare Tunnel (cloudflared) — expose an app publicly, with zero open ports.**
If you want an app visible on the internet under your own domain, you don't open a port (dangerous). Instead, the server reaches **out** to Cloudflare, creating a private tunnel. Public visitors hit Cloudflare; Cloudflare relays it over that pre-made tunnel to your server. Your house never opens its door. (This is the *last* thing added — only after apps run locally.)

**c) ufw — the firewall.**
The base rule at the host level: deny everything coming in except SSH, Traefik (80/443), the k3s API (LAN only) and k3s' own pod/service ranges. Outbound is left open — custom egress rules clash with k3s networking.

**The beginner takeaway — three "doors", don't mix them up:**
- **Traefik** = routes traffic *inside* the house.
- **Cloudflare Tunnel** = lets the *public* reach a chosen app (outbound-only, safe) — hardened with Cloudflare Access so only *you* get through.
- **Firewall** = locks all the other doors.

> **No VPN here.** Admin access is **LAN-only** (SSH over your home network). Since you don't administer the box away from home, there's no Tailscale/WireGuard — the Cloudflare Tunnel is the *only* tunnel, and it's for *public app* exposure, not for admin.

Read `13-cloudflared.md` and `16-ufw.md` — and watch how each one answers a different question.

---

## Decision 7 — Safety nets: restic + sops/age

Two tools protect you from two different disasters.

- **restic** = *backups*. It copies your Postgres data to an **external USB disk** (not the same disk — a backup on the same disk isn't a real backup). If the laptop's SSD dies, you restore from the USB.
- **sops + age** = *secrets*. They encrypt passwords and keys so you can keep them in Git without leaking them. The private key never gets committed.

**The beginner takeaway:** restic saves you from a dead disk; sops/age saves you from a leaked secret. Both are non-negotiable habits, not nice-to-haves.

---

## Decision 8 — Your Mac (the control machine): toolchain + Ansible + kubectl

A few tools don't run on the server at all — they run on **your Mac** to *drive* the server:

- **`scripts/mac/install-toolchain.sh`** installs your client tools (ansible, kubectl, helm, pgcli, age, sops) via Homebrew — one command, reproducible.
- **Ansible** configures the server from code (install packages, create users, set up services) — reproducibly. Reinstall the box and one command rebuilds it.
- **kubectl** deploys and manages your workloads.

**The beginner takeaway:** the server runs *services*; your Mac runs *tools that manage them*. The install script is the toolbox, `Ansible` is the recipe book, `kubectl` is the remote control.

---

## The whole picture, in one paragraph

Ubuntu + systemd is the **foundation**. Ansible configures it from code, and `scripts/mac/install-toolchain.sh` keeps your client tools installed. On top, k3s + containerd run your **workloads as containers**, self-healing if they crash — and **KEDA** scales them to **zero** when idle, so functions don't waste RAM (the memory goal, done the Kubernetes way). Postgres is the durable store, fed by Vector for logs and metrics. GitHub + Actions build and store your code, the server pulls it and `kubectl apply` deploys — **push-to-deploy**, with no CI running on the box. Traefik (bundled with k3s) + Cloudflare Tunnel expose apps safely (added last, hardened with Cloudflare Access), while ufw keeps the box **closed** and admin is **LAN-only**. restic backs it up off-box (optional), and sops/age keeps secrets out of Git.

**Read that paragraph twice.** Once it makes sense, you understand the whole architecture.

---

## The connections, drawn

### The two sides: your Mac vs. the server

```mermaid
graph TD
    subgraph MAC["Your Mac (control machine)"]
        BREW[install-toolchain.sh]
        CLI[kubectl]
        ANS[Ansible]
        SOPS[sops + age]
    end
    subgraph SRV["linux-server (Ubuntu)"]
        SD[systemd]
        K3S[k3s]
        CTR[containerd]
        TRF[Traefik]
        CFD[cloudflared]
        PG[Postgres]
        VEC[Vector]
        RES[restic]
        FW[ufw]
    end
    BREW -->|installs| CLI
    BREW -->|installs| ANS
    ANS -->|SSH, configures| SD
    SOPS -->|encrypts secrets for| ANS
    SD -->|runs| K3S
    SD -->|runs| PG
    SD -->|runs| VEC
    SD -->|runs| CFD
    K3S -->|bundles| CTR
    K3S -->|bundles| TRF
    CLI -->|kubectl apply| K3S
```

### The main loop — push code, get a running app

```mermaid
graph LR
    Dev[You: git push] --> GH[GitHub]
    GH -->|trigger| ACT[GitHub Actions]
    ACT -->|build + push image| GHCR[GHCR]
    Server[Server pulls image] --> GHCR
    Server -->|kubectl apply| K3S[k3s]
    K3S -->|pull image| CTR[containerd]
    CTR -->|run| POD[Pod / app]
```

### Logs & metrics

```mermaid
graph LR
    POD[Pods / apps] -->|logs| VEC[Vector]
    SD[systemd journal] -->|logs| VEC
    VEC -->|write| PG[Postgres]
    PG -->|retention| Free[Keeps disk from filling]
```

### Public access (optional, safe)

```mermaid
graph LR
    Pub[Internet visitor] --> CDN[Cloudflare edge]
    CDN -->|tunnel| CFD[cloudflared]
    CFD --> TRF[Traefik]
    TRF --> K3S[k3s]
```

### Backups & admin access

```mermaid
graph LR
    PG[Postgres] -->|dump| RES[restic]
    RES -->|encrypted| USB[External USB disk]
    You[You] -->|SSH on LAN| SRV[Server]
```

---

## Reading order & index

| # | Tool | File | One-line role |
|---|------|------|---------------|
| 01 | Ubuntu Server | `tools/01-ubuntu-server.md` | The operating system |
| 02 | systemd | `tools/02-systemd.md` | Keeps services running |
| 03 | Toolchain | `tools/03-toolchain.md` | Installs your client tools (Homebrew) |
| 04 | Ansible | `tools/04-ansible.md` | Provisions the server from code |
| 05 | containerd | `tools/05-containerd.md` | Runs containers (no Docker) |
| 06 | Kubernetes (k3s) | `tools/06-kubernetes.md` | Runs your workloads as containers |
| 07 | kubectl | `tools/07-kubectl.md` | Deploys and manages workloads |
| 08 | KEDA | `tools/08-keda.md` | Scales workloads to zero (functions) |
| 09 | Postgres | `tools/09-postgres.md` | Stores app data + logs |
| 10 | Vector | `tools/10-vector.md` | Ships logs/metrics to Postgres |
| 11 | GitHub Actions | `tools/11-github-actions.md` | Git + hosted CI/CD + registry |
| 12 | Traefik | `tools/12-traefik.md` | Ingress controller (bundled with k3s) |
| 13 | cloudflared | `tools/13-cloudflared.md` | Public access, no open ports |
| 14 | restic | `tools/14-restic.md` | Off-box backups |
| 15 | sops + age | `tools/15-sops-age.md` | Encrypts secrets in Git |
| 16 | ufw | `tools/16-ufw.md` | Host firewall (inbound-only) |

