# faas-cli

## What it is (beginner)

`faas-cli` is the **command-line tool** you use to talk to `faasd` from your control machine. You write a config file describing your functions, then `faas-cli` builds and deploys them.

## What it does here

- **Builds** function images (turns your code into a container image; in CI this build runs on GitHub Actions — see `10-github-actions.md`).
- **Pushes** images to the registry (GHCR; see `10-github-actions.md`).
- **Deploys** functions to faasd (see `faasd.md`).
- Manages function secrets and lists/gets their status.

## Key commands

```sh
faas-cli build -f stack.yml     # build function images
faas-cli push  -f stack.yml     # push images to the registry
faas-cli up    -f stack.yml     # build+push+deploy in one go
faas-cli list                    # list deployed functions
faas-cli logs <name>            # view function logs
faas-cli secret create <name>   # store a secret
```

## Key concept — `stack.yml`

A `stack.yml` file (in this repo under `faasd/`) declares every function: its name, image, the language template, environment vars, and the `com.openfaas.scale.zero=true` label that enables scale-to-zero.

## Beginner's mental model

If faasd is the kitchen, `faas-cli` is the remote control you hold: you describe the dishes (functions) in `stack.yml`, and `faas-cli` tells the kitchen what to cook, package, and plate.

## Why this matters here

Deployments are driven by GitHub Actions building an image, then the server pulling it and calling `faas-cli` — there's no Flux/GitOps now, so `faas-cli` is exactly how "code lands on the server when you push to Git."
