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

## Decision 2 — No Kubernetes. Here's the honest reason.

This is the most important decision in the whole project, so let's be straight about it.

The original goal said "Kubernetes." Kubernetes is wonderful — but it's a *big* program that permanently holds onto RAM just to run itself (the "control plane"), even when your apps are idle. On a normal server with 16–32 GB, that's fine. On **8 GB**, that permanent cost is the very thing we're trying to avoid.

**So we chose faasd instead** — a tiny single program that runs "functions" (small bits of code) and, crucially, **stops them completely when nobody's using them** (called "scale to zero"). Idle app = zero RAM. That's the whole memory trick in one idea.

**The beginner takeaway:** we traded Kubernetes' power for faasd's *frugality*. On 8 GB, frugality wins. The cost (which we accept deliberately) is losing Kubernetes' convenient ecosystem — we drive deployments with simpler tools instead.

> Read `06-faasd.md` to really get "scale to zero." It's the heart of the project.

---

## Decision 3 — Functions on demand: faasd + containerd

**What we chose:** `faasd` talks to `containerd` to actually run each function as a container.

**Why, in plain words:**
- `containerd` = the **engine** that runs containers. (You may have heard of Docker — modern Docker *uses* containerd underneath. We skip Docker's extra layer to save memory.)
- `faasd` = the **driver** that tells that engine "start this function now, stop it when idle."

**The beginner takeaway:** every app ("function") is a small package. faasd wakes it up when a request arrives and puts it back to sleep when requests stop. Sleeping apps cost nothing.

---

## Decision 4 — Storing data: Postgres + Vector

**What we chose:** Postgres (a database) stores two things: your *app data*, and your *logs/metrics*. Vector ("the shipper") carries logs and metrics into Postgres.

**Why, in plain words:**
- Your apps need somewhere durable to keep their data → **Postgres**, the reliable standard.
- The goal also says "logs and metrics in Postgres." But logs don't magically move themselves — something has to *carry* them there. That carrier is **Vector**, a tiny tool that reads logs and writes them into the database.

**The beginner takeaway:** Postgres is the *filing cabinet*; Vector is the *courier* that files the mail. Together they satisfy one requirement with two cooperating tools.

> One honest caveat: Postgres isn't *designed* for enormous log volumes. We add "partitioning + retention" (splitting tables by time and auto-deleting old rows) so the tiny 128 GB disk never fills up. Read `08-postgres.md` and `09-vector.md` for the details.

---

## Decision 5 — Build & deploy automatically: GitHub + Actions + GHCR

**What we chose:** GitHub (hosted Git) plus GitHub Actions (hosted CI) plus GitHub Container Registry (GHCR, the image store).

**Why, in plain words:** you wanted "deploy automatically when I push code." Here's the chain:

1. You `git push` to **GitHub**.
2. GitHub triggers **Actions**, which builds your code on GitHub's machines (nothing runs on your 8 GB box).
3. The built "image" is stored in **GHCR**.
4. Your server **pulls** the new image and uses `faas-cli` to deploy it to faasd.

**The beginner takeaway:** GitHub is the *off-site factory*. Push code → it builds → the server collects the result and deploys it. The clever bit: because your server is "closed," it reaches **out** to GitHub — GitHub never reaches **in**.

> `faas-cli` (`07-faas-cli.md`) is the remote control that puts the pulled image to work — there's no GitOps tool, so this pull-then-deploy is how code actually lands on the server.

---

## Decision 6 — Reachable but safe: Caddy + Cloudflare Tunnel + firewall

This is where the "closed and protected" goal lives, and it has a few cooperating pieces. Let's untangle them, because they do **different** jobs and beginners often confuse them.

**a) Caddy — the front door (with HTTPS).**
Caddy is a *reverse proxy*: it receives web requests and forwards them to the right app, automatically handling encryption (HTTPS). One clean entry point for everything. (Note: Caddy is added *after* local testing — see the task order.)

**b) Cloudflare Tunnel (cloudflared) — expose an app publicly, with zero open ports.**
If you want an app visible on the internet under your own domain, you don't open a port (dangerous). Instead, the server reaches **out** to Cloudflare, creating a private tunnel. Public visitors hit Cloudflare; Cloudflare relays it over that pre-made tunnel to your server. Your house never opens its door. (This is the *last* thing added — only after apps run locally.)

**c) ufw/nftables — the firewall.**
The base rule at the host level: deny everything coming in, and only allow a short list of things going out.

**The beginner takeaway — three "doors", don't mix them up:**
- **Caddy** = routes traffic *inside* the house.
- **Cloudflare Tunnel** = lets the *public* reach a chosen app (outbound-only, safe) — hardened with Cloudflare Access so only *you* get through.
- **Firewall** = locks all the other doors.

> **No VPN here.** Admin access is **LAN-only** (SSH over your home network). Since you don't administer the box away from home, there's no Tailscale/WireGuard — the Cloudflare Tunnel is the *only* tunnel, and it's for *public app* exposure, not for admin.

Read `11-caddy.md`, `12-cloudflared.md`, and `15-ufw-nftables.md` — and watch how each one answers a different question.

---

## Decision 7 — Safety nets: restic + sops/age

Two tools protect you from two different disasters.

- **restic** = *backups*. It copies your Postgres data to an **external USB disk** (not the same disk — a backup on the same disk isn't a real backup). If the laptop's SSD dies, you restore from the USB.
- **sops + age** = *secrets*. They encrypt passwords and keys so you can keep them in Git without leaking them. The private key never gets committed.

**The beginner takeaway:** restic saves you from a dead disk; sops/age saves you from a leaked secret. Both are non-negotiable habits, not nice-to-haves.

---

## Decision 8 — Your Mac (the control machine): toolchain + Ansible + faas-cli

A few tools don't run on the server at all — they run on **your Mac** to *drive* the server:

- **`scripts/mac/install-toolchain.sh`** installs your client tools (ansible, pgcli, faas-cli, sops, age) via Homebrew/pipx — one command, reproducible.
- **Ansible** configures the server from code (install packages, create users, set up services) — reproducibly. Reinstall the box and one command rebuilds it.
- **faas-cli** deploys your functions.

**The beginner takeaway:** the server runs *services*; your Mac runs *tools that manage them*. The install script is the toolbox, `Ansible` is the recipe book, `faas-cli` is the remote control.

---

## The whole picture, in one paragraph

Ubuntu + systemd is the **foundation**. Ansible configures it from code, and `scripts/mac/install-toolchain.sh` keeps your client tools installed. On top, faasd + containerd run **functions that scale to zero** — the memory-saving heart of the project. Postgres is the durable store, fed by Vector for logs and metrics. GitHub + Actions build and store your code, the server pulls it and faas-cli deploys — **push-to-deploy**, with no CI running on the box. Caddy + Cloudflare Tunnel expose apps safely (added last, hardened with Cloudflare Access), while ufw/nftables keeps the box **closed** and admin is **LAN-only**. restic backs it up off-box (optional), and sops/age keeps secrets out of Git.

**Read that paragraph twice.** Once it makes sense, you understand the whole architecture.

---

## The connections, drawn

### The two sides: your Mac vs. the server

```mermaid
graph TD
    subgraph MAC["Your Mac (control machine)"]
        BREW[install-toolchain.sh]
        CLI[faas-cli]
        ANS[Ansible]
        SOPS[sops + age]
    end
    subgraph SRV["linux-server (Ubuntu)"]
        SD[systemd]
        FAASD[faasd]
        CTR[containerd]
        CAD[Caddy]
        CFD[cloudflared]
        PG[Postgres]
        VEC[Vector]
        RES[restic]
        FW[ufw/nftables]
    end
    BREW -->|installs| CLI
    BREW -->|installs| ANS
    ANS -->|SSH, configures| SD
    SOPS -->|encrypts secrets for| ANS
    SD -->|runs| FAASD
    SD -->|runs| GIT
    SD -->|runs| PG
    SD -->|runs| VEC
    SD -->|runs| CFD
    SD -->|runs| CAD
    CLI -->|deploys functions| FAASD
```

### The main loop — push code, get a running app

```mermaid
graph LR
    Dev[You: git push] --> GH[GitHub]
    GH -->|trigger| ACT[GitHub Actions]
    ACT -->|build + push image| GHCR[GHCR]
    Server[Server pulls image] --> GHCR
    Server -->|faas-cli deploy| FAASD[faasd]
    FAASD -->|pull image| CTR[containerd]
    CTR -->|run| FN[Function]
```

### Logs & metrics

```mermaid
graph LR
    FN[Functions] -->|logs| VEC[Vector]
    SD[systemd journal] -->|logs| VEC
    VEC -->|write| PG[Postgres]
    PG -->|retention| Free[Keeps disk from filling]
```

### Public access (optional, safe)

```mermaid
graph LR
    Pub[Internet visitor] --> CDN[Cloudflare edge]
    CDN -->|tunnel| CFD[cloudflared]
    CFD --> CAD[Caddy]
    CAD --> FAASD[faasd]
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
| 03 | Toolchain | `tools/03-toolchain.md` | Installs your client tools (Homebrew/pipx) |
| 04 | Ansible | `tools/04-ansible.md` | Provisions the server from code |
| 05 | containerd | `tools/05-containerd.md` | Runs containers (no Docker) |
| 06 | faasd | `tools/06-faasd.md` | Runs functions, scales to zero |
| 07 | faas-cli | `tools/07-faas-cli.md` | Deploys functions |
| 08 | Postgres | `tools/08-postgres.md` | Stores app data + logs |
| 09 | Vector | `tools/09-vector.md` | Ships logs/metrics to Postgres |
| 10 | GitHub Actions | `tools/10-github-actions.md` | Git + hosted CI/CD + registry |
| 11 | Caddy | `tools/11-caddy.md` | Reverse proxy + HTTPS |
| 12 | cloudflared | `tools/12-cloudflared.md` | Public access, no open ports |
| 13 | restic | `tools/13-restic.md` | Off-box backups |
| 14 | sops + age | `tools/14-sops-age.md` | Encrypts secrets in Git |
| 15 | ufw + nftables | `tools/15-ufw-nftables.md` | Host firewall |

