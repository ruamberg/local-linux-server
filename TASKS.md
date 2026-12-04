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

## Phase 2 — Toolchain & host provisioning (source of truth) ✅ done

> Status (2026-12-04): toolchain on the Mac; playbook applied — roles `base`, `network`, `k3s`, `postgres`, `vector` all green.

### 2.1 Install the control-machine toolchain (Mac side — one-time)

Run the repo's one-shot installer (installs ansible, kubectl, helm, pgcli, age, sops via Homebrew):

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

### 2.3 Create the `ansible` user (server — one-time)

Ansible logs in as a dedicated `ansible` user with **its own key** (not your personal one): passphrase-protected, passphrase in the macOS Keychain, key valid only from the LAN, passwordless sudo. No sudo password anywhere.

```sh
# 1. on the Mac — creates ~/.ssh/ansible_ed25519 (asks for a passphrase) and prints the public key
sh scripts/mac/create-ansible-key.sh

# 2. on the server (logged in as yourself) — deletes any old 'ansible' user, asks you to paste the public key
cd ~/linux-server && git pull
sudo sh scripts/server/create-ansible-user.sh

# 3. on the Mac — must print sudo-ok
ssh -i ~/.ssh/ansible_ed25519 -o IdentitiesOnly=yes ansible@192.168.178.100 'sudo -n true && echo sudo-ok'
```

> **Trade-off:** anyone with a shell as `ansible` is root without a second check. Accepted: single operator, key-only SSH, LAN-only admin. The real protection is the key's passphrase (stolen Mac) and `from="192.168.178.0/24"` (leaked key).
>
> **Rotate the key:** delete `~/.ssh/ansible_ed25519*` on the Mac and repeat steps 1–3.

### 2.3b Point the inventory at the real server

`ansible/hosts.yml` (on the Mac):

```yaml
all:
  hosts:
    server:
      ansible_host: 192.168.178.100   # your real server IP
      ansible_user: ansible           # created in 2.3
      ansible_become: true
      admin_user: ruamberg            # human admin (gets ~/.kube/config)
      timezone: Etc/GMT-1
      lan_cidr: 192.168.178.0/24
      k3s_version: v1.37.3+k3s1
```

### 2.4 Validate + apply the playbook (drives the SERVER over SSH)

```sh
# on the Mac — this SSHes INTO the server and applies config there
cd /Users/ruamberg/dev/linux-server
ansible-playbook -i ansible/hosts.yml --syntax-check ansible/site.yml

# dry run first — shows what WOULD change, changes nothing
ansible-playbook -i ansible/hosts.yml ansible/site.yml --check --diff

# apply
ansible-playbook -i ansible/hosts.yml ansible/site.yml
```

> `base`, `network`, `k3s`, `postgres`, `vector` are real roles; `cloudflared`, `backup` are still **stubs**. Each phase below = "fill in the role, re-run the playbook" (use `--tags <role>` to run just one). The effect lands **on the server**.

---

## Phase 3 — Network security (closed & protected) ✅ done

Implemented in the `network` role → `[playbook] --tags network`. Equivalent `[manual]` commands (on the server):

```sh
# [manual] on the server — rules first, enable last (never lock out SSH)
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow OpenSSH
sudo ufw allow from 10.42.0.0/16 to any      # k3s pods -> host   (required by k3s with ufw)
sudo ufw allow from 10.43.0.0/16 to any      # k3s services -> host
sudo ufw allow from 192.168.178.0/24 to any port 6443 proto tcp   # k3s API, LAN only
sudo ufw allow 80/tcp                        # Traefik HTTP
sudo ufw allow 443/tcp                       # Traefik TLS
sudo ufw enable
sudo systemctl enable --now systemd-resolved
```

> ⚠️ **Do NOT add a custom nftables egress allow-list.** It clashes with k3s's flannel CNI — this exact mistake broke apt/git/faasd during the install. Keep the firewall to ufw **inbound-only**.

> ⚠️ **Without the `10.42/16` + `10.43/16` rules**, ufw's deny-incoming blocks pods from reaching the host — including the host's Postgres (Phase 6).

---

## Phase 4 — Kubernetes (k3s) ✅ done

k3s `v1.37.3+k3s1` running, node `berg-server` **Ready**, Traefik + CoreDNS + metrics-server up, `nginx` test Deployment running. Whole node at idle: **~950 Mi RAM**.

Reproducible via the `k3s` role (`[playbook] --tags k3s`). It pins `k3s_version`, keep `/etc/rancher/k3s/k3s.yaml` root-only and give the admin user a `0600` `~/.kube/config`.

### Verify

```sh
# on the server
sudo systemctl status k3s
kubectl get nodes

# on the Mac (already configured: ~/.kube/config -> https://192.168.178.100:6443)
kubectl get nodes
kubectl top node
```

### kubectl from a new Mac

```sh
# on the Mac
scp ruamberg@192.168.178.100:.kube/config ~/.kube/config
sed -i '' 's/127.0.0.1/192.168.178.100/' ~/.kube/config
```

## Phase 4b — KEDA (scale-to-zero functions) `[ ]`

Install KEDA + its HTTP add-on so Deployments scale to **0** when idle:

```sh
# [manual] on the server — see scripts/server/install-keda.sh
sudo sh scripts/server/install-keda.sh
sudo kubectl get pods -n keda   # wait for keda + http-add-on pods Running
```

Then deploy a scale-to-zero function (Deployment + HTTPScaledObject):

```sh
# on the Mac
kubectl apply -f k8s/myapp.yaml
kubectl apply -f k8s/myapp-scaledobject.yaml
kubectl get httpscaledobjects   # confirm it's created
```

> The `HTTPScaledObject` references the Deployment and sets `replicas: min: 0` → idle = 0 pods = no RAM. This is the "functions, not always-on containers" goal on Kubernetes.

> ⚠️ **Routing gotcha:** the Traefik `Ingress` must point at the KEDA **interceptor** (`keda-add-ons-http-interceptor-proxy`, namespace `keda`, port `8080`), **not** at your app's Service. The interceptor holds the request, wakes the Deployment from 0, then forwards. Point the Ingress at the app directly and a scaled-to-zero app never wakes up.

> **RAM math:** KEDA core + HTTP add-on cost roughly **~300 MB** resident on their own. An idle Go function is ~10–20 MB. Scale-to-zero only pays for itself once you have many idle functions — consider installing KEDA when the first real function exists (Phase 7), not before.

---

## Phase 5 — Git + CI/CD (react to Git pushes) ✅ done

> Live since 2026-12-04: `curl http://192.168.178.100/hello` → `hello world`.

**Decision (2026-12-04):** this repo is **public** and stays public, so **no self-hosted runner** (a fork PR could run code on the server). Deploys are **pull-based**:

```
push to main (functions/hello/**)
  └─► GitHub Actions (hosted): build image → ghcr.io/ruamberg/local-linux-server/hello:<sha>
        └─► bot commit: k8s/apps/hello/deployment.yaml image → <sha>
              └─► server: deployer.timer (every 2 min) → git pull + kubectl apply -R -f k8s/apps
```

| Piece | Where |
|---|---|
| Function code | `functions/hello/` (Go, scratch image, non-root) |
| Workflow | `.github/workflows/hello.yml` |
| Manifests | `k8s/apps/hello/` (Deployment, Service, Ingress `/hello`) in namespace `apps` |
| Server side | Ansible role `deployer`: system user `deployer` (no sudo), kubeconfig limited to namespace `apps` via RBAC, `deployer.timer` |

```sh
# after a push: watch the build, then (≤2 min later) the rollout
kubectl -n apps get pods -w
curl http://192.168.178.100/hello          # -> hello world

# on the server — deploy logs
journalctl -u deployer -n 20
```

> **GHCR package must be public** (the server pulls without credentials). After the first build: GitHub → your profile → Packages → `local-linux-server/hello` → Package settings → Change visibility → Public.
>
> **Your local `main` falls behind** after each build (the bot commits the tag) — `git pull` before your next push.
>
> **Adding a function:** copy `functions/hello` + `k8s/apps/hello` + the workflow, rename. The deployer applies everything under `k8s/apps/` (namespace `apps` only).

---

## Phase 6 — Postgres (apps + logs/metrics) ✅ done · host metrics `[ ]`

`[playbook] --tags postgres,vector`. What's on the server:

- **Postgres 16** (systemd), tuned for 8 GB (`conf.d/10-server.conf`: 512 MB shared_buffers, 50 connections). DBs `apps` + `logs`.
- **Pods → host Postgres:** `listen_addresses='*'`, `pg_hba` allows `10.42.0.0/16` with scram-sha-256, ufw allows `10.42.0.0/16`. The LAN **cannot** reach 5432 (no ufw rule).
- **Vector** (systemd, `MemoryMax=256M`): journald (info and above) → `logs.journal` (timestamp, host, unit, priority, message) over the unix socket, peer auth as DB role `vector` — no password.
- **Retention:** `logs-retention.timer` deletes rows older than 7 days (`journal` + `app_logs`), daily 03:15.
- **Per-app databases:** list the app in `postgres_apps` (`hosts.yml`) → Ansible creates DB + role `<app>`, generates a password **on the server** and stores it only in the k8s Secret `apps/<app>-db` (`PGUSER`/`PGPASSWORD`/`PGDATABASE`). The Deployment adds `PGHOST` = node IP via the downward API (`status.hostIP`). Run the `postgres` role **before** pushing an app that needs its Secret.
- **App logs:** Vector tails `/var/log/pods/apps_*` (needs `CAP_DAC_READ_SEARCH` — pod logs are root-only), parses the CRI line → `logs.app_logs` (timestamp, namespace, pod, container, stream, message).
- **Example — `hello`:** records every request in `hello.visits` and logs `level=info msg=visit n=N path=…`.

```sh
# on the server — peek at logs
sudo -u postgres psql -d logs -c "select timestamp, unit, message from journal order by timestamp desc limit 20"
sudo -u postgres psql -d logs -c "select timestamp, pod, message from app_logs order by timestamp desc limit 20"
sudo -u postgres psql -d hello -c "select * from visits order by id desc limit 10"
```

Next (not done): host metrics as a Vector source; daily partitions if the log tables grow large.

---

## Phase 7 — Explore your own functions

Use the working infra (Phases 4–5) to move your personal test workflow onto the server as Go/Node functions. No fixed app yet.

---

## Phase 8 — Ingress polish (Traefik, defer)

k3s bundles **Traefik** as its ingress controller; nothing to install. Configure Ingress resources for workloads once apps are proven locally.

```sh
# [manual] verify Traefik is running on the server
# Traefik is a pod inside k3s, not a systemd service
kubectl -n kube-system get pods -l app.kubernetes.io/name=traefik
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
