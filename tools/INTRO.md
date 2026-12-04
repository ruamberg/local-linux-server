# INTRO — Welcome to the toolbox

**Start here.**

This folder explains every tool used in this project, one file per tool, written for someone who has never used them before. The number at the start of each filename tells you the **order to read them in** — from the ground up.

## How to read this folder

1. **Read `TOOLS.md` first** — it's the big picture: a teacher-style tour of *why* we use these tools and *how they connect*. Then come back here.

2. **Then read the numbered files in order** (01 → 15). Each one assumes you've read the ones before it:

| # | File | What you'll learn |
|---|------|-------------------|
| 01 | `01-ubuntu-server.md` | The operating system — the foundation of everything |
| 02 | `02-systemd.md` | How the server keeps its services running |
| 03 | `03-toolchain.md` | How your own Mac gets the right tools (Homebrew/pipx) |
| 04 | `04-ansible.md` | How the server is configured automatically |
| 05 | `05-containerd.md` | How containers actually run |
| 06 | `06-kubernetes.md` | How Kubernetes (k3s) runs your workloads |
| 07 | `07-kubectl.md` | How you deploy and manage them |
| 08 | `08-postgres.md` | Where your data lives |
| 09 | `09-vector.md` | How logs/metrics get into the database |
| 10 | `10-github-actions.md` | GitHub + hosted CI/CD (build & deploy on push) |
| 11 | `11-caddy.md` | The front door + HTTPS |
| 12 | `12-cloudflared.md` | Public access without opening ports |
| 13 | `13-restic.md` | Backups that survive a dead disk |
| 14 | `14-sops-age.md` | Keeping secrets out of Git |
| 15 | `15-ufw-nftables.md` | The firewall |

## A tip for beginners

You don't have to memorize every command. The goal is the **mental model** in each file — the one-line "what it is" and the "beginner's mental model" section. Once you can picture *what each tool does and who talks to whom*, the commands are easy to look up.

If you ever feel lost, jump back to `TOOLS.md` and re-read the "Why these, together" paragraph — that single paragraph ties the whole thing back together.
