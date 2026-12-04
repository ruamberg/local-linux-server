# restic

## What it is (beginner)

`restic` is a **backup tool**. It makes encrypted, deduplicated snapshots of your data and stores them somewhere *other than* the original disk — so if the disk dies, you can restore.

## What it does here

- Backs up **Postgres data** (via dumps) and critical config to an **external USB disk** (or an offsite target).
- Provides the project's only real disaster-recovery (there's no redundancy on a single node).

## Key concepts

- **Snapshot** — a point-in-time copy.
- **Deduplication** — only stores changed data, saving space and time.
- **Repository (restic repo)** — the storage location for snapshots.
- **Encryption** — backups are encrypted at rest.

## Key commands

```sh
restic init -r /media/backup          # create a repo once
restic backup /path/to/data -r /media/backup
restic snapshots -r /media/backup     # list snapshots
restic restore <id> -r /media/backup --target /restore
```

## Beginner's mental model

restic is the *off-site archive*: it periodically photocopies (compresses + encrypts) your important files and files them in a secure location. If the office floods, you rebuild from the archive.

## Why this matters here — a hard rule

A backup on the **same disk** is *not* a backup: if that disk dies, so do both the data and the "backup." This project's DR rule is that restic snapshots live **off-box** (external USB or offsite), and a restore is actually tested.
