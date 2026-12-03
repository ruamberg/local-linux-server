# mise

## What it is (beginner)

`mise` (pronounced "meez") is a **tool version manager** for your *control machine* (your Mac), not the server. It installs the exact versions of command-line tools you need — `faas-cli`, Ansible, `pgcli`, `sops`, `age`, etc. — and pins them in a file (`mise.toml`) so every machine gets the same versions.

Think of it like a package manager, but it can install many tools from many sources, and it locks down versions precisely.

## What it does here

- Declares all client-side tools in `mise.toml` (see the file at repo root).
- Installs them all with one command: `mise install`.
- Makes those tools (and not different versions) available in your shell.

## Key commands

```sh
mise install              # install everything in mise.toml
mise use --apply <tool>   # add a tool at a version
mise ls                   # list installed tools
```

## Why this matters here

You use several CLIs to talk to the server remotely, and you want *every* machine you manage from to have matching versions (e.g. `faas-cli` from the same line as the server's faasd). `mise` makes that reproducible — the `mise.toml` is part of the source of truth.

## Beginner's mental model

`mise` is a toolbox that stocks your workbench (control machine) with the right tools, in the right versions, from a single shopping list. It does **not** run on the server — it's for *your* machine that drives the server.

## Note

- Some exact tool backend names in `mise.toml` (e.g. `opentofu` vs `tofu`) are worth confirming with `mise ls-remote <tool>` before first `mise install`.
