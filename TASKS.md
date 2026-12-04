# TASKS.md

Ordered implementation plan for transforming the MacBook Pro 13" 2017 (A1708) into the local Linux server described in `README.md`. Work top-to-bottom; each task builds on the last.

> Symbols: `[ ]` = not started · `[-]` = in progress · `[x]` = done
> ⚠️ = decision/risk point to resolve before continuing.

**Scope decision (single operator, local-first):** everything is built and tested over the **local IP first**. Public exposure (Cloudflare Tunnel) and off-box backup are **deferred to the end**. No Tailscale/WireGuard — the only tunnel is Cloudflare; admin is **LAN-only**.

---

## The operating model (read this before any command)

There are **two machines**, but **one source of control**:

| Machine | Role |
|---------|------|
| **Control machine** (your Mac) | Runs the toolchain (`install-toolchain.sh`), `ansible` (drives changes), `kubectl`, `pgcli`. |
| **Server** (`berg-server`, the laptop) | Everything the project *deploys* lands here: k3s (Kubernetes), Postgres, Vector, cloudflared. |

**Ansible is the single mechanism** that installs/configures everything **on the server**. It runs *from* the control machine and connects over SSH — Ansible is **agentless** (nothing is installed on the server to run it; it just needs SSH + Python).

So a step like "install Postgres" actually means: *"add a Postgres task to the Ansible role, then run `ansible-playbook` from the Mac, which SSHes into the server and installs Postgres there."*

**Convention in this file:**

- `[playbook]` = a step you run from the Mac that changes the **server** via Ansible (the intended, reproducible path).
- `[manual]` = a direct command run **on the server** over SSH (a stopgap used only until the matching Ansible role is written).

Any command not tagged `[playbook]` runs directly **on the server** (or is clearly SSH context).

---

## Phase 0 — Hardware check (go/no-go) ✅ done

## Phase 1 — Host foundation ✅ done

Stock Ubuntu 24.04 LTS, headless/lid-closed, SSH key-only (no root), timezone `Etc/GMT-1`, unattended-upgrades enabled — all done manually during install.

---

## Phase 2 — Toolchain & host provisioning (source of truth)

### 2.1 Install the control-machine toolchain (Mac side — one-time)

Run the repo's one-shot installer (installs ansible, kubectl, pgcli, age, sops via Homebrew/pipx):

```sh
# on the Mac (control machine)
cd /Users/ruamberg/dev/linux-server
sh scripts/mac/install-toolchain.sh
```

### 2.2 Install Ansible collection (Mac side)

```sh
# on the Mac
ansible-galaxy collection install community.general
```

### 2.3 Point the inventory at the real server

Edit `ansible/hosts.yml` (on the Mac) to use your **real** IP + user:

```sh
vi /Users/ruamberg/dev/linux-server/ansible/hosts.yml
```

```yaml
all:
  hosts:
    server:
      ansible_host: 192.168.178.100   # your real server IP
      ansible_user: ruamberg
      ansible_become: true
```

### 2.4 Validate + apply the playbook (drives the SERVER over SSH)

```sh
# on the Mac — this SSHes INTO the server and applies config there
cd /Users/ruamberg/dev/linux-server
ansible-playbook --syntax-check ansible/site.yml

# apply — add --ask-become-pass (-K) because the user needs a sudo password
# (unless you've granted passwordless sudo to the ansible user)
ansible-playbook -i ansible/hosts.yml ansible/site.yml --ask-become-pass
```

> **Why `--ask-become-pass`:** `ansible_become: true` makes every task escalate to sudo. If the ansible user isn't a *passwordless* sudoer, Ansible fails with `Missing sudo password`. The `-K` flag prompts for it interactively. (Alternative: grant `NOPASSWD` sudo, but avoid storing `ansible_become_password` in plaintext in a public repo.)

> The roles are **stubs** right now. Each phase below = "fill in the role, re-run the playbook." The effect lands **on the server**.

---

## Phase 3 — Network security (closed & protected)

Implemented in the `network` role → run via `[playbook]`. Until then, the equivalent `[manual]` commands (on the server):

```sh
# [manual] on the server
sudo ufw default deny incoming
sudo ufw allow ssh
sudo ufw enable
```

Egress allow-list via nftables (ufw can't do fine outbound cleanly):

```sh
# [manual] on the server
sudo nft add table inet filter
sudo nft add chain inet filter out '{ type filter hook output priority 0 ; policy drop ; }'
sudo nft add rule inet filter out ct state established,related accept
sudo nft add rule inet filter out udp dport 53 accept
sudo nft add rule inet filter out udp dport 123 accept
sudo nft add rule inet filter out tcp dport 443 accept
```

DNS:

```sh
# [manual] on the server
sudo systemctl enable --now systemd-resolved
```

---

## Phase 4 — Kubernetes (k3s)

Goal: single-node k3s **on the server**, driven by the `k3s` role.

### 4.1 Install k3s on the server

```sh
# [manual] until the k3s role is written — see scripts/server/bootstrap-k8s.sh
curl -sfL https://get.k3s.io | sudo sh -
```

### 4.2 Verify on the server

```sh
sudo systemctl status k3s
sudo k3s kubectl get nodes
```

### 4.3 Deploy a workload (via `kubectl` from the Mac)

```sh
# on the Mac (kubectl talks to the server over its kubeconfig)
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml   # or copy it to ~/.kube/config
kubectl create deployment nginx --image=nginx
kubectl expose deployment nginx --port=80 --type=NodePort
kubectl get pods,svc
```

---

## Phase 5 — Git + CI/CD (react to Git pushes)

- Function source = **public** GitHub repos (free unlimited hosted runners).
- This infra repo = **private**.
- GitHub Actions builds images → pushes to **GHCR** (runs on GitHub, not the server).
- The **server pulls** + deploys (pull-based, because GitHub can't reach a closed box).

---

## Phase 6 — Postgres (apps + logs/metrics)

Installed **on the server** via the `postgres` role (`[playbook]`). Manual equivalent:

```sh
# [manual] on the server
sudo apt update
sudo apt install -y postgresql
sudo systemctl enable --now postgresql

sudo -u postgres psql -c "CREATE DATABASE apps;"
sudo -u postgres psql -c "CREATE DATABASE logs;"
```

Short retention (partitioning / TimescaleDB) + **Vector** → Postgres: also `[playbook]` (roles `postgres`, `vector`).

---

## Phase 7 — Explore your own functions

Use the working infra (Phases 4–5) to move your personal test workflow onto the server as Go/Node functions. No fixed app yet.

---

## Phase 8 — Ingress polish (Traefik, defer)

k3s bundles **Traefik** as its ingress controller; nothing to install. Configure Ingress resources for workloads once apps are proven locally.

```sh
# [manual] verify Traefik is running on the server
sudo systemctl status traefik 2>/dev/null || kubectl -n kube-system get pods | grep traefik
```

---

## Phase 9 — Public exposure (Cloudflare Tunnel, last)

`[playbook]` (role `cloudflared`). Deferred until local apps are solid. Harden with Cloudflare Access + WAF before exposing.

---

## Phase 10 — Optional backups (USB disk, last)

`[playbook]` (role `backup`). Manual equivalent:

```sh
# [manual] on the server
sudo apt install -y restic
sudo restic init --repo /media/backup
sudo restic backup /var/lib/postgresql --repo /media/backup
```

Test a restore.

---

## Phase 11 — Hardening & docs

Run services unprivileged, `sops`+`age` secrets, runbooks under `docs/`, final power-cut reboot test.

---

## Standing risk list

- **SSD death** (2017-2018 13" known issue) — Phase 0.
- **Swollen battery** fire hazard.
- **8 GB RAM ceiling** — keep functions/metrics memory-limited; CI is off-box.
- **128 GB fills silently** — image GC, log rotation, short retention (Phases 4–6).
- **Single node = no HA** — restic is the only DR.
- **Closed network vs. updates** — unattended-upgrades is the compromise.
- **Public exposure is the highest-risk step** — harden Cloudflare Tunnel (Phase 9).
