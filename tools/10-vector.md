# Vector

## What it is (beginner)

Vector is a **data pipeline tool** — a "log/metrics shipper." It continuously reads logs and metrics from one place, transforms them if needed, and writes them to another.

## What it does here

- **Reads** logs from `journald` (see `systemd.md`) and from k3s pod logs (`/var/log/pods`).
- **Reads/scrapes** metrics.
- **Writes** them into **Postgres** (see `postgres.md`) — fulfilling the "logs/metrics in Postgres" goal.

Without Vector, nothing would *actually move* logs/metrics into Postgres; the database would just sit empty.

## Key concepts

- **Source** — where data comes from (journald, files, metrics endpoints).
- **Sink** — where data goes (here: Postgres).
- **Pipeline** — the source → transform → sink path, described in a config file.

## Beginner's mental model

Vector is the *mailroom/courier*: it picks up mail (logs/metrics) from every desk, sorts it, and files it into the cabinet (Postgres). Daily, the filing cabinet's retention rules throw out old mail so it doesn't overflow.

## Why this matters here

It's the connective tissue between "the services produce logs/metrics" and "Postgres stores them." One small, efficient process (fits the 8 GB budget) instead of a heavy observability stack.
