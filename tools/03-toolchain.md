# Toolchain install (Homebrew + pipx)

## What it is (beginner)

Your Mac needs the *client* tools that manage the server: `ansible`, `faas-cli`, `pgcli`, `sops`, `age`. Instead of a dedicated version manager, this project installs them all with **one script** using **Homebrew** (and `pipx` for Python tools).

- **Homebrew** — the macOS package manager (`brew install <tool>`).
- **pipx** — installs Python CLI tools in isolation (`pipx install <tool>`).

## What it does here

- One command installs everything:
  ```sh
  sh scripts/mac/install-toolchain.sh
  ```
- The script installs `ansible`, `pgcli`, `faas-cli`, `age`, `sops` via Homebrew.

## Why not mise

Earlier we tried **mise** (a tool version manager) to pin these tools, but it caused friction:
- Several tools aren't in mise's registry under their obvious names (`faas-cli` → `openfaas-cli`; `pgcli` has no entry).
- Python tools (`ansible`) required mise's uv/uvx integration, which wasn't set up.

For a handful of well-known CLIs, **Homebrew/pipx is simpler and more reliable** than a version manager. So `mise.toml` was removed and the script is the single source of truth for the toolchain.

## Key commands

```sh
sh scripts/mac/install-toolchain.sh   # install the whole toolchain
brew list                         # see what's installed
```

## Beginner's mental model

The script is a *shopping list*: run it once on your Mac and it buys (installs) every tool you need to operate the server. It runs on the **Mac**, not the server.
