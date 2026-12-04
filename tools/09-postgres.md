# Postgres

## What it is (beginner)

PostgreSQL ("Postgres") is a **relational database**: a program that stores your data in structured tables and answers queries. It's reliable, open source, and the standard choice for durable application data.

## What it does here

Two roles (per `GOALS.md`):

1. **Application data** — the databases your apps read/write.
2. **Logs/metrics storage** — it receives logs and metrics shipped in by Vector (see `vector.md`).

## How it runs here

- Installed as a **bare Postgres running under systemd** (see `systemd.md`) — not in a container and not via a Kubernetes operator (that required K8s, which we dropped).
- Memory-tuned for the 8 GB box (e.g. `shared_buffers` kept modest).

## Key concepts

- **Database** — a named container of tables (e.g. one DB per app, plus one DB for logs/metrics).
- **Table** — rows + columns, like a spreadsheet.
- **Partitioning / TimescaleDB** — splitting huge tables by time so log data doesn't become one unwieldy blob. Important here because logs are high-volume.
- **Retention** — auto-deleting old log data so the 128 GB disk never fills.

## Beginner's mental model

Postgres is the *filing cabinet*. Apps put records in and pull them out. Logs/metrics are a special, fast-growing drawer that needs scheduled clean-out (retention) so it doesn't overflow the room (disk).

## Why this matters here

Postgres is the machine's single source of durable truth. Backups (see `restic.md`) target Postgres because losing the database = losing the apps' data.

## Note

Plain Postgres is a poor fit for *unbounded* high-volume logs — hence partitioning/TimescaleDB + retention. This is a deliberate compromise to satisfy the "logs/metrics in Postgres" goal; revisit if log volume grows.
