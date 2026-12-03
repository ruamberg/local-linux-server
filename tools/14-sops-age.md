# sops + age

## What they are (beginner)

Two small tools that work together to keep **secrets** (passwords, API keys, tokens) safe when stored in Git.

- **age** — a simple encryption tool. Provides the encryption keys.
- **sops** — "Secrets OPerationS": encrypts *only the values* in YAML/JSON/`.env` files, leaving the structure readable. Works with age (or other key backends).

Together: `sops` uses `age` keys to encrypt a secrets file, so you can commit the encrypted file to Git without ever committing the secret in plain text.

## What they do here

- Encrypt secret values (GitHub/GHCR credentials, Cloudflare/Let's Encrypt tokens…) so they can live in this repo safely.
- Provide a **rotate-secrets** workflow (re-encrypt under a new key when needed).

## Key concepts

- **age key** — a public/private keypair. Public key encrypts; private key decrypts.
- **`sops` encrypted file** — keys/names stay readable; only values are encrypted.
- **Committed, not plaintext** — the encrypted file is safe (ish) in version control; the private key is **never** committed.

## Key commands

```sh
age-keygen -o key.txt                 # generate a key pair (kept secret!)
sops --encrypt --age <pubkey> secrets.yaml
sops --decrypt secrets.yaml
sops updatekeys secrets.yaml          # rotate to a new key
```

## Beginner's mental model

`sops` is a *redaction pen*: it blacks out only the sensitive bits of a document (values), leaving the headings readable, so the document can be shared/stored. `age` is the *lock* on the filing cabinet holding the pen's key.

## Why this matters here

"Never commit a secret in plain text" is a hard rule. `sops`+`age` is the mechanism that lets secrets be part of the reproducible, Git-managed source of truth without leaking them.

## Note

This pairs with Ansible: secrets are encrypted at rest in the repo and decrypted only at provisioning/run time (`TASKS.md` Phases 2 and 10).
