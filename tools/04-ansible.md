# Ansible

## What it is (beginner)

Ansible is an **automation tool**: it takes plain-text instructions ("playbooks") and performs them on the server over SSH — installing packages, creating users, writing config files, starting services — without you typing it all by hand. No agent needed on the server, just SSH.

It's how you turn a freshly-installed Ubuntu box into a configured server, repeatably and from code (the `ansible/` folder in this repo).

## What it does here

- Installs and configures all host-level pieces: users, SSH hardening, firewall, DNS, packages.
- Sets up each service as a `systemd` unit (see `systemd.md`).
- Configures users, ufw, packages, and systemd units — the things a config-management tool (not OpenTofu/Terraform) is built for.

## Key concepts

- **Inventory** (`hosts.yml`) — the list of servers and how to reach them.
- **Playbook** (`site.yml`) — the list of steps to run.
- **Role** (`roles/<name>/tasks/main.yml`) — a reusable group of steps for one concern (postgres, network, k3s…).
- **Idempotent** — running it twice changes nothing the second time (safe to re-run).

## Key commands

```sh
ansible-playbook -i ansible/hosts.yml ansible/site.yml                   # run the playbook
ansible-playbook -i ansible/hosts.yml ansible/site.yml --check --diff    # dry run: show changes, apply none
ansible-playbook -i ansible/hosts.yml --syntax-check ansible/site.yml      # check for errors without running
```

## Beginner's mental model

Ansible is a *recipe book*. The inventory says "which kitchen", the playbook says "what to cook", and the roles are individual recipes. Run the playbook, and every kitchen ends up configured identically.

## Why this matters here

The whole host becomes reproducible code. If the SSD dies or you reinstall, `ansible-playbook` rebuilds the server in minutes instead of re-typing dozens of commands. That's the "single source of truth" goal from `GOALS.md`.
