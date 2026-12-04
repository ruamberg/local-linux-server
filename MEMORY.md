# MEMORY.md — Project context for future sessions

> Distilled from the long design conversation. Read this first if you're picking up this project in a new chat, so you don't relitigate decisions already made.

## 1. What this project is

Turn a **MacBook Pro 13" 2017 (A1708 / EMC 3164 / `MacBookPro14,1`)**, 8 GB RAM + 128 GB SSD, into a **local Linux server** for running self-hosted functions. Repo is the single source of truth.

## 2. Hardware — facts that changed the plan

- **No T2 chip.** The T2 launched in 2018; the 2017 A1708 predates it. Standard (removable) **NVMe SSD** visible to stock Linux, **no Touch Bar**, no Startup Security Utility. Stock Ubuntu installs directly — **no t2linux, no Secure Boot dance**.
- **macOS version:** 13.7.8 (Ventura), the last macOS for this model → firmware is already final, nothing to update.
- **Backlight:** `/sys/class/backlight/acpi_video0` is the working path. Kernel logs `i915 ... Skipping intel_backlight registration`, but writing to `acpi_video0/brightness` **does** blank the screen. (Brightness is runtime-only; resets to full on boot.)
- **Known risk:** 2017-2018 13" SSD-death issue; swollen battery is a fire hazard in 24/7 use.
- **Wi-Fi:** Broadcom, needs firmware (`broadcom-sta-dkms`). Ethernet adapter is the reliable path.

## 3. Architecture — the big decisions (do NOT re-open without a reason)

- **Kubernetes (k3s) is the runtime.** Single-node k3s (bundles containerd + flannel CNI + Traefik ingress). Chosen **deliberately to follow industry standard**, overriding the earlier lean-RAM concern — the ~300-500 MB control-plane cost is now an *accepted tradeoff*. (faasd was tried and abandoned: it proved unstable on this host — dead install URL, containerd "text file busy", CNI flapping — with zero functions deployed.)
- **Git/CI/CD is GitHub, not self-hosted Gitea.** GitHub + GitHub Actions (hosted) + GitHub Container Registry (GHCR). Deployment is **pull-based** (server pulls image from GHCR, then `kubectl apply`/`rollout`) because GitHub can't reach a closed box.
  - **Function/app repos are public** (deliberate): free + unlimited hosted runners. **This infra repo (`ruamberg/local-linux-server`) is also PUBLIC** — user chose (2026-12-04) to keep it public. So: never commit secrets, and **no self-hosted runner** (fork PRs could run code on the server).
  - Cost: $0 for personal use; watch ~$12/mo Actions compute (private) and 500 MB GHCR storage.
- **Postgres** = bare `postgres` via systemd (no CNPG operator for now). Used for app data **and** logs/metrics.
- **Vector** ships logs/metrics → Postgres (kept, with **short retention**).
- **KEDA provides scale-to-zero on top of k3s.** KEDA (CNCF autoscaler) + its HTTP add-on scales Deployments to **0 replicas** when idle and back up on HTTP traffic — the "functions don't waste RAM" goal, now built on Kubernetes. Knative was considered but its 6 GB+ single-node requirement is too heavy for 8 GB.
- Toolchain on the control machine: **Ansible** + **kubectl** + **pgcli** + **sops/age**, plus **helm**, all installed via **Homebrew** (`scripts/mac/install-toolchain.sh`). **mise was removed**. Host config is Ansible-only.
- **Ingress:** **Traefik** (bundled with k3s), not Caddy. **Networking:** ufw deny-inbound + allow ssh/80/443, 6443 LAN-only, and k3s ranges `10.42/16` + `10.43/16` (required, else pod→host traffic breaks). No egress rules. Cloudflare Tunnel deferred to the end.
- **No Tailscale/WireGuard** — admin is LAN-only; the Cloudflare tunnel is the *only* tunnel, and it's for public apps, not admin.

## 4. Sequencing (local-first, public-last)

1. Hardware check → 2. OS install → 3. network/firewall → 4. **k3s (Kubernetes)** → 4b. **KEDA** (scale-to-zero) → 5. GitHub CI/CD → 6. Postgres+Vector → 7. explore own functions → 8. Traefik/local polish → 9. Cloudflare Tunnel (public, hardened with Access) → 10. USB backup (optional, last).

**Cloudflare Tunnel → USB backup are DEFERRED to the end, after apps work over local IP.**

## 5b. Install challenges actually hit (and solved)

These happened during the real install — document them so the next run (or a reinstall) skips the rabbit holes.

- **No `nano`/`vi` on the minimized image** — use `cat << EOF` or `printf >` to write files, or install `nano` once online. (User prefers **vi**, not `cat << EOF`, going forward.)
- **Ethernet interface was DOWN with no IP.** Fix: bring it up + netplan config with `dhcp4: true`. The adapter is `enx00e04c680023` (ASIX AX88179); it showed `Link status: 1` (link up) but no `inet` until netplan was pointed at it. Wi-Fi (`wlp2s0`) needs `broadcom-sta-dkms`.
- **`dhclient` not installed + hangs** — don't bother with `dhclient`; Ubuntu's **netplan** does DHCP (and it's the tool to use).
- **Netplan files must be `chmod 600`** or `netplan apply` warns (they contain the Wi-Fi password).
- **Console font too small / no editor** — `sudo dpkg-reconfigure console-setup` or `setfont` to enlarge. Settled by SSHing from the Mac instead (Mac terminal is resizable).
- **Backlight:** kernel logs `i915 ... Skipping intel_backlight registration`, but `acpi_video0` is the *working* control. Manual `echo 0 > /sys/class/backlight/acpi_video0/brightness` blanks it; `scripts/server/brightness.sh` wraps this. Runtime-only (resets on boot).
- **SSH password-auth "comes back"** — cloud-init writes `50-cloud-init.conf` with `PasswordAuthentication yes`, overriding the hardening. sshd keeps the **first** value it reads and drop-ins load alphabetically, so `50-cloud-init.conf` beats a `99-*` drop-in. Fix: drop-in named **`00-hardening.conf`** (what the Ansible `base` role writes) with `PasswordAuthentication no` + `KbdInteractiveAuthentication no` + `PermitRootLogin no`. Verify with `sudo sshd -T | grep passwordauthentication` (must show `no`). Now **key-only**.
- **Timezone** target `Etc/GMT-1` (UTC+1 fixed, no DST), enforced by the Ansible `base` role. (Found still `UTC` on 2026-12-04 — the manual step never stuck.)
- **No LUKS** (no auto-unlock on pre-T2 hardware; breaks unattended reboot).
- **`su` fails** by design (root is locked); use `sudo`.
- **Ansible `Missing sudo password`** — `ansible_become: true` forces sudo and `ruamberg` needs a password. Interim fix was a gitignored `.env` (`ANSIBLE_BECOME_PASS`). **Final (2026-12-04): dedicated `ansible` user** with its **own** key `~/.ssh/ansible_ed25519` (passphrase in macOS Keychain, `from=` LAN-only, `IdentitiesOnly`), `NOPASSWD` sudo. Key: `scripts/mac/create-ansible-key.sh`; user: `scripts/server/create-ansible-user.sh` (deletes old user, prompts for the pasted pubkey, refuses keys already authorized elsewhere). User decided a sudo password in `.env` adds nothing (same Mac holds key + .env). Inventory: `ansible_user: ansible`, `admin_user: ruamberg` (kubeconfig owner). Claude is denied reading `.env` (`.claude/settings.json`).
- **faasd was abandoned** — it fought us repeatedly (dead `get.faasd.com`, containerd "text file busy", `CHDIR` crash, and persistent CNI flapping where LAN connections intermittently timed out with a *silent* journal). **Decision: pivot to k3s (Kubernetes) to follow industry standard.** (The faasd teardown/bootstrap scripts were deleted after the pivot; see git history.) Key faasd gotchas for the record: no `/healthz` endpoint (use `/system/functions`, which returns `401` until auth), and clean reinstall needs `rm -rf /var/lib/cni /etc/cni`.

## 6. Open todos / unsettled items

- **Vector** live since 2026-12-04: journald → `logs.journal`, pod logs of ns `apps` → `logs.app_logs` (unix socket, peer auth, 7-day retention via systemd timer, `CAP_DAC_READ_SEARCH` to read root-only `/var/log/pods`). Host metrics not yet shipped.
- **App DB pattern (2026-12-04):** `postgres_apps` in hosts.yml → DB + role per app; password generated on the server, stored only in k8s Secret `apps/<app>-db`; pods use `PGHOST=status.hostIP`. `hello` uses it (`hello.visits`).
- **Scratch images + rollouts:** use `lifecycle.preStop.sleep` (no `sleep` binary in scratch) or rollouts 502 briefly.
- **No graceful shutdown in `hello` (decided 2026-12-04):** with preStop sleep, a rollout test gave 141×200 + 1 dropped request (Go exits on SIGTERM, Traefik's reused connection hangs). Accepted for hello. **Add `srv.Shutdown()` on SIGTERM for functions that write data** — copying hello as a template would inherit the gap.
- **Minimized image has no `cron`** — use systemd timers.
- **Server is on Wi-Fi** (`wlp2s0` = .100), not the Ethernet adapter — likely cause of flaky `no route to host`.
- **faasd leftovers:** disabled `faasd`, `faasd-provider`, `containerd` unit files + `openfaas0` bridge still exist (inactive). Clean up when convenient.
- **Root LV is only 54 GB of the 128 GB SSD** — `lvextend -r -l +100%FREE` when needed.
- **LUKS** was explicitly skipped (no auto-unlock on pre-T2; breaks unattended reboot).
- **Screen-blank automation** was attempted and reverted (udev lid match didn't fire); manual brightness via `scripts/server/brightness.sh` works.
- **Static vs DHCP-reserved IP** — leaning router reservation over static-in-netplan (safer, no collisions).
- **CI/CD (Phase 5) decided 2026-12-04:** hosted Actions builds `functions/<fn>` → GHCR + bot-commits the image tag into `k8s/apps/<fn>/`; server `deployer.timer` (Ansible role `deployer`, user `deployer`, kubeconfig RBAC-limited to namespace `apps`) pulls + `kubectl apply -R -f k8s/apps` every 2 min. GHCR packages must be public (no pull secret) and named `ghcr.io/<owner>/<repo>/<fn>` — a bare `ghcr.io/<owner>/<fn>` push is `denied` for GITHUB_TOKEN.
- **KEDA** not installed yet; its ~300 MB baseline only pays off with many idle functions — install with the first real function.

## 7. Repo files (current)

```
GOALS.md          # project goals
README.md         # the source-of-truth doc + "keep docs in sync" rule
TASKS.md          # phased plan (11 phases)
UBUNTU-INSTALL.md # standalone install guide
MEMORY.md         # this file
ansible/          # roles: base, network, k3s, postgres, vector (real, applied 2026-12-04); cloudflared, backup (stubs)
tools/            # INTRO.md, TOOLS.md + 16 numbered per-tool docs (01-16)
scripts/          # mac/install-toolchain.sh; server/{install-keda,enable-services,brightness,battery}.sh
```

## 8. Important rules established

- **Keep docs in sync:** any tech/architecture decision change in README/GOALS/TASKS must also update `tools/*.md`, `tools/TOOLS.md`, `tools/INTRO.md`.
- **No `cat << EOF` suggestions** — the user uses **vi**. Give vi-edit commands.
- **Don't run `chmod`/terminal commands on the Mac** — the user is operating on the server over SSH; commands assume the server.
- Single operator; harden Cloudflare Tunnel with Access before any public exposure.

## 9. Server specifics (as installed)

- Hostname/user: `berg-server`, user `ruamberg`.
- Ethernet adapter: `enx00e04c680023` (ASIX AX88179). Wi-Fi: `wlp2s0`.
- Netplan files live under `/etc/netplan/` (must be `chmod 600`).
- Backlight at `acpi_video0`; battery likely at `BAT0` (unconfirmed).
- k3s `v1.37.3+k3s1` installed and Ready (2026-12-04); idle node ~950 Mi RAM. Mac `~/.kube/config` points at `https://192.168.178.100:6443`.
- ufw on 2026-12-04 still had faasd-era `8080` and unrestricted `6443` open to Anywhere; the `network` role deletes both.
- Seen 2026-12-04: Mac → server intermittently `no route to host` (ping fails, TCP works on retry) — watch for flaky LAN/ARP.
