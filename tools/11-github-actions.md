# GitHub + GitHub Actions + GHCR

## What it is (beginner)

GitHub is a **hosted Git service** — the well-known website where people store code and collaborate. It has three parts this project uses:

1. **Git repositories** — where your code and this whole project live, "in the cloud" (on GitHub's servers, not your laptop or server).
2. **GitHub Actions** — GitHub's **hosted CI/CD**: when you `git push`, it runs automated jobs (build, test, deploy) on GitHub's own machines. You don't run or maintain them.
3. **GitHub Container Registry (GHCR)** — GitHub's built-in place to store container images.

## What it does here

Three roles, mirroring the old self-hosted design but *outside* the server:

1. **Git hosting** — stores all project code (the source of truth). Being on GitHub means the code survives any failure of *your* server — there's no local Git service to lose.
2. **GitHub Actions (CI/CD)** — when you `git push`, it triggers a workflow that builds your function image. This is the "reacts to Git deployments" goal.
3. **GHCR (container registry)** — stores built app images, which the k3s node pulls via containerd when a Deployment asks for them (see `05-containerd.md` and `06-kubernetes.md`).

## Key concepts

- **Repository** — a Git project on GitHub.
- **Workflow** — a YAML file (`.github/workflows/*.yml`) describing the build/deploy steps.
- **Image** — the built container snapshot pushed to GHCR, tagged with a version the Deployment will reference.
- **Runner** — the machine that runs your jobs. Here it's GitHub's **hosted runner** (free), not one you maintain.
- **GHCR** — GitHub's image registry, where built images are pushed and pulled from.

## Cost (personal use)

- **Function repos are kept `public`** in this project **on purpose**: GitHub-hosted runners are **free and unlimited** for public repos (for private repos there's a ~$12/month included-compute allowance, then paid overage).
- Remaining free-tier limits to note: **500 MB** of GitHub Packages (GHCR) storage. Small Go/Node function images stay far under this.
- This is the *only* reason the function source is public; see the tradeoff below.

## A key difference from self-hosting (deploy trigger)

Because GitHub is **external**, it can't reach your *closed* server directly. So deployment is **pull-based**, not push-based:

- GitHub Actions builds the image and pushes it to GHCR (nothing needs to reach *in*).
- The workflow then **commits the new image tag** into `k8s/apps/<fn>/deployment.yaml`.
- Your server **pulls**: `deployer.timer` runs `git pull` + `kubectl apply -R -f k8s/apps` every 2 minutes, so k3s rolls out the new image (see `07-kubectl.md`).
- **No self-hosted runner:** this repo is public, and a runner on a public repo lets a fork PR run code on your server.

This matters for the "closed network" goal: the server only ever makes **outbound** connections to GitHub/GHCR.

## Beginner's mental model

GitHub is the **factory located off-site**:
- It keeps your blueprints (repos).
- When you push a change, its hosted machines (Actions) build the product and shelve it (GHCR).
- Your server — the *storefront* — phones the factory to say "send me the latest product," then k3s swaps it onto the shelf (rolls out the new image).

## Why this matters here

Switching from self-hosted Gitea to GitHub:
- **Frees server RAM** — no Gitea process and no CI runners living on your 8 GB box.
- **Removes a single point of failure** — the code and CI live on GitHub's redundant infrastructure, not your one laptop.
- **Costs you platform lock-in** — you now depend on a third-party SaaS (GitHub), and builds/deploys need outbound internet to GitHub/GHCR.
- **Public code is visible** — you trade *privacy* of your function source for *free unlimited CI*. This infra repo is public too, so **secrets never go in Git** (sops/age-encrypted at most); the server pulls it without credentials.

## Note (source of truth)

The source of truth now lives on GitHub by default, which already satisfies the "external mirror" requirement that the old Gitea design needed to add manually.
