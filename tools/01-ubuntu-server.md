# Ubuntu Server

## What it is (beginner)

Ubuntu Server is an operating system — the foundation everything else runs on. "Desktop" Ubuntu has windows and a mouse; **Server** edition has no graphical interface, just a command line made for running services 24/7. It's based on Linux.

In this project, your MacBook's old macOS is replaced by Ubuntu Server, turning the laptop into a dedicated server.

## What it does here

- Booting the machine and managing the hardware (CPU, RAM, SSD, network).
- Running all the services (faasd, Postgres…) as background processes.
- Providing `systemd` (see `systemd.md`) to start/stop/restart those services automatically.

## Key concepts

- **Package manager (`apt`)** — installs software: `sudo apt install postgresql`.
- **`systemd`** — the service manager that keeps things running on boot.
- **Repositories** — vetted sources `apt` downloads from.

## A beginner's mental model

Ubuntu Server is the *house*. Postgres/faasd are the *appliances* plugged into it. `apt` is the store you buy appliances from; `systemd` is the power strip that turns them on at boot and restarts them if they crash.

## Quick facts

- Version used: 24.04 LTS ("Noble"). LTS = Long Term Support (years of security updates).
- No graphical desktop — you interact over SSH (see below) or the keyboard.
