# systemd

## What it is (beginner)

`systemd` is the service manager built into Ubuntu Server. It has one job: **keep things running**. It starts services when the server boots, restarts them if they crash, and lets you stop/start/check them.

Every program that runs continuously (faasd, Postgres, Vector, cloudflared) is registered as a **unit** — a "service" — that systemd supervises.

## What it does here

- Starts all services automatically on boot, in the right order.
- Restarts a service if it crashes (`Restart=always`).
- Shows status and logs: `systemctl status postgresql`, `journalctl -u faasd`.

## Key commands

```sh
systemctl status <service>   # is it running? show details
systemctl start <service>    # start now
systemctl stop <service>     # stop now
systemctl enable <service>   # start on boot
systemctl disable <service>  # don't start on boot
journalctl -u <service>      # read a service's logs
```

## Why this matters here

Because there's no Kubernetes, `systemd` **is** the orchestration layer. Each service is one unit with its own unprivileged user (see `README.md` "isolation without K8s"). If a service dies, systemd brings it back — that's the "self-healing" we'd otherwise get from a container orchestrator.

## Beginner's mental model

`systemd` is the building's superintendent: when the building powers on, it goes room to room turning the equipment on, and it keeps an eye out for anything that stops working.
