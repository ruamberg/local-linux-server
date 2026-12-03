# TASKS.md

Ordered implementation plan for transforming the MacBook Pro 13" 2017 (A1708) into the local Linux server described in `README.md`. Work top-to-bottom; each task builds on the last.

> Symbols: `[ ]` = not started · `[-]` = in progress · `[x]` = done
> ⚠️ = decision/risk point to resolve before continuing.

**Scope decision (single operator, local-first):** everything is built and tested over the **local IP first**. Public exposure (Caddy routing + Cloudflare Tunnel) and off-box backup are **deferred to the end**, added only after apps run locally. No Tailscale/WireGuard — the only tunnel is Cloudflare; all admin/direct connections are **LAN-only**.

---

## Phase 0 — Hardware check (go/no-go)

This is a **2017 (A1708)** model: **no T2 chip**, standard NVMe SSD, no Touch Bar — so a stock Ubuntu install works directly (no t2linux). The real gates are below.

- [ ] ⚠️ **Confirm the SSD is healthy** while macOS still runs (`system_profiler SPStorageDataType` / check SMART). A known 2017-2018 13" failure is the SSD dying (esp. after sleep); a 24/7 server mostly avoids sleep, but verify it's sound before relying on it.
- [ ] ⚠️ **Battery:** a swollen battery in a 24/7 machine is a fire hazard — replace it before this thing runs unattended.
- [ ] Acquire a **USB-C Ethernet adapter** (Broadcom Wi-Fi on this model may be flaky/need firmware on Linux — Ethernet is the reliable path for a server).
- [ ] ⚠️ **Verify the go/no-go:** Ubuntu boots headless with the lid closed, SSD visible, keyboard/trackpad work, Wi-Fi either works or you've settled on Ethernet.

## Phase 1 — Host foundation

- [ ] ⚠️ **Battery:** replace a swollen battery before unattended use (see Phase 0).
- [ ] Configure **lid-closed headless** operation (disable sleep on lid close, logind/HandleLidSwitch=ignore).
- [ ] **Thermals & fans:** install/config fan control (`mbpfan`); verify it holds temperature under load.
- [ ] Configure **auto power-on after outage** (RTC "restore on AC power loss"); confirm a hard power-cut reboot comes up clean.
- [ ] Install **Ubuntu Server 24.04 LTS** (stock, unmodified — no T2 kernel needed).
- [ ] Create a non-root sudo user; harden SSH (key-only, no root login).
- [ ] ⚠️ If using Wi-Fi, install **Broadcom firmware** (`broadcom-wl` / `b43`); otherwise rely on the Ethernet adapter.
- [ ] Static IP / reserved DHCP lease on the LAN; timezone, NTP, hostname.
- [ ] Enable **unattended-upgrades** (security only) — a closed box still drifts.

## Phase 2 — Toolchain & host provisioning (source of truth)

- [ ] Add `mise.toml` pinning `faas-cli`, `tofu` (only if used), `pgcli`, `age`/`sops`, `ansible`.
- [ ] Write **Ansible** playbooks under `ansible/` for host config: users, SSH, ufw, DNS, packages, systemd services (faasd, Vector, Postgres).
- [ ] No OpenTofu for host config (no native users/ufw/packages providers). If OpenTofu is ever used, decide where `.tfstate` lives and protect it (never commit).
- [ ] Lint/validate: `ansible-playbook --syntax-check`, shellcheck on scripts, `tofu fmt -check` where applicable.
- [ ] Apply host config; record the changeset.

## Phase 3 — Network security (closed & protected)

- [ ] ufw: **deny inbound**; use `ufw`/nftables **deny-outgoing** with an egress allow-list (DNS `53`, NTP `123`, HTTPS `443` for images/packages/CF). (No CNI to conflict with now, so deny-outgoing is safe.)
- [ ] Note: "allow 443 out" allows *all* of 443 — ufw can't filter by domain; accept this rather than over-engineering an egress proxy.
- [ ] `systemd-resolved` internal resolver + upstream forwarding (Cloudflare/Quad9), optional DoT/DoH.
- [ ] **Isolation without K8s:** run each service as its own systemd unit + unprivileged user; restrict egress per service where possible.
- [ ] **Admin access is LAN-only** (SSH over the local network; no VPN/Tailscale). Verify SSH is unreachable from outside the LAN.
- [ ] Verify: no inbound from internet; egress only to the allow-list.

## Phase 4 — Functions (faasd)

- [ ] Install **faasd** (via Ansible) on **containerd** — single Go binary, no Docker/K8s.
- [ ] Deploy a sample **Go** (or Node) function with `faas-cli up`.
- [ ] ⚠️ Confirm **scale-to-zero** works: set `com.openfaas.scale.zero=true` on the function, set `faas-idler` `inactivity_duration`/`reconcile_interval` (default 10m/5m); verify idle → 0 replicas (memory released) → cold-start on request → auto scale-down.
- [ ] Cold-start tuning: adjust gateway `probe_interval`/`probe_count`, and set a custom `/_/ready` endpoint for slow-starting functions.
- [ ] ⚠️ gVisor decision: faasd can run functions under gVisor (`runsc`) for stronger isolation at a cold-start/RAM cost (especially Node.js). Default non-gVisor; adopt only if you need the sandboxing.
- [ ] Tune scale-down cooldown + function memory limits to avoid churn vs. genuinely reclaim RAM.

## Phase 5 — Git + CI/CD (react to Git pushes)

- [ ] Host the source of truth on **GitHub** (**public** function repos) — no self-hosted Git service, so the repo is already external and survives any server outage. Public repos also make GitHub-hosted runners **free and unlimited**.
- [ ] ⚠️ Public-repo caveat: the code is visible to anyone. Keep *this* infra/deploy repo private (it holds config + encrypted secrets); only the *function* source repos are public.
- [ ] Configure **GitHub Actions** workflows to build function images (hosted runners — no on-box runner memory cost) and push them to **GitHub Container Registry (GHCR)**.
- [ ] ⚠️ Deploy trigger: GitHub (external) can't reach a closed box. Have the server **pull** the new image and deploy — a small outbound poller (or a GHCR webhook over an outbound connection) that runs `faas-cli deploy` when a new image tag appears.
- [ ] Wire a sample repo: push → GitHub Actions builds + pushes image to GHCR → server pulls + `faas-cli deploy` rolls out the function.
- [ ] Smoke-test the full loop end-to-end over the **local IP**.

## Phase 6 — Postgres (apps + logs/metrics)

- [ ] Install **Postgres** via systemd (no CNPG — that required K8s); memory-tune `shared_buffers` etc. for 8 GB.
- [ ] Create app database(s) + a dedicated logs/metrics database.
- [ ] Enable **partitioning** (or **TimescaleDB**) for log/metric tables; set **short retention** (e.g. days, not months) so the 128 GB disk never fills.
- [ ] Deploy **Vector** to tail `journald`/faasd logs + scrape metrics → Postgres; keep **short retention** on both logs and metrics. Verify data lands and is queryable.

## Phase 7 — Explore your own functions (purpose phase)

- [ ] ⚠️ **Goal:** there's no fixed app yet — use the now-working infra to build functions that explore how to move *your* personal test workflow (build/run/test loops) onto this server.
- [ ] Write 1–2 throwaway functions (Go/Node) exercising the full loop: code → GitHub → GHCR → faasd → scale-to-zero, all over local IP.
- [ ] Validate the memory headroom and cold-start behavior under your real usage before committing to anything public.

## Phase 8 — Local routing polish (Caddy, over local IP only)

- [ ] ⚠️ **Deferred from earlier:** only now (apps proven locally) add **Caddy** as a reverse proxy / HTTPS for *internal* access — test it over the **local IP**, not a public domain.
- [ ] Route faasd (and later any other service) through Caddy; confirm access works on the LAN.

## Phase 9 — Public exposure (Cloudflare Tunnel, last)

- [ ] ⚠️ **Only after local apps are solid** (Phase 7–8) — create a public domain + Cloudflare account; run **`cloudflared`** routing to Caddy.
- [ ] ⚠️ **Harden the tunnel before exposing anything (single operator):** use Cloudflare Access (or a strong auth layer) so *only you* can reach apps through the tunnel; enable Cloudflare's edge TLS/WAF; confirm **no inbound ports** are open on the host.
- [ ] Expose **one** app over the domain; default everything else stays internal-only.

## Phase 10 — Optional backups (USB disk, last)

- [ ] ⚠️ **Optional / deferred:** attach the **spare USB disk** and run **restic** for Postgres dumps + critical config (off-box).
- [ ] ⚠️ Same-disk dumps are *not* DR — only the USB/off-box copy counts.
- [ ] **Test a restore** from backup into a clean host; document the runbook under `docs/`.

## Phase 11 — Hardening & docs

- [ ] Run each service as an unprivileged user; limit `cloudflared` and any public-facing privileges.
- [ ] Rotate-secrets workflow with `sops`+`age`; verify nothing secret is committed.
- [ ] Write runbooks: Postgres DR, faasd/containerd upgrade, disk-full response, Cloudflare tunnel hardening/recovery.
- [ ] Final checklist: pull power/reboot and confirm clean, unattended recovery (lid closed, fans ok, auto power-on).

---

## Standing risk list

- **Hardware:** a known 2017-2018 13" failure is the **SSD dying** (see Phase 0) — confirm it's healthy before relying on this box.
- **Swollen battery** in a 24/7 machine is a fire hazard — replace before unattended use.
- **8 GB RAM is the ceiling.** faasd + Postgres + Vector can still exceed budget; keep functions and metrics memory-limited. (CI runs on GitHub, not on-box — a net RAM win.)
- **128 GB SSD fills silently.** Image GC (containerd), log rotation, and **short** Postgres retention are set early (Phases 4–6).
- **Single node = no HA.** off-box restic backups (Phase 10) are the only real DR.
- **Closed network vs. updates.** Egress is allow-list-only; a stale box is an insecure box — unattended-upgrades is the compromise.
- **Public exposure is the highest-risk step.** Harden the Cloudflare Tunnel (Phase 9) with Access + WAF before exposing anything, since this is a single-operator box.
