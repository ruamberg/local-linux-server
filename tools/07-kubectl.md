# kubectl

## What it is (beginner)

`kubectl` is the **command-line tool** you use to talk to your Kubernetes cluster (k3s here — see `06-kubernetes.md`) from your control machine. You write YAML files describing what should run, then `kubectl` sends those to the cluster and reports what's going on.

It's the standard, one-and-only way to operate Kubernetes — every cluster, big or small, is driven through this same tool.

## What it does here

- **Applies** manifests — turns your YAML into live Deployments/Services in the cluster (`kubectl apply`).
- **Rolls out** updates — replaces running pods with new image versions (`kubectl rollout`), progressing without downtime.
- **Inspects** state — lists and describes pods, deployments, and services (`kubectl get`, `kubectl describe`).
- **Views logs** — streams a running pod's output (`kubectl logs`).
- **Manages secrets** — stores sensitive values the apps need (`kubectl create secret`).

## Key commands

```sh
kubectl apply -f deploy.yml        # create/update resources from a manifest
kubectl get pods                   # list running pods
kubectl get deployments            # list deployments and their replica counts
kubectl describe pod <name>        # detailed status of one pod
kubectl logs <pod>                 # stream a pod's logs
kubectl rollout status deployment/<name>   # watch a rollout finish
kubectl rollout restart deployment/<name>  # restart pods (pick up a new image)
kubectl create secret generic <name> --from-literal=key=value
```

## Key concept — manifests

Unlike faasd's single `stack.yml`, Kubernetes declares resources in **manifest files** (usually YAML, stored in this repo). Each manifest describes what you want: a `Deployment` (which `ghcr.io/...` image to run, how many replicas), a `Service` (how pods are reached), and an `Ingress` (how outside traffic gets in). You `kubectl apply` these, and the cluster reconciles itself to match.

## Beginner's mental model

If k3s is the kitchen, `kubectl` is the order pad you write on and hand to the chef. You describe the dishes (manifests), and `kubectl` relays them; the kitchen keeps cooking to match, and you ask it back "what's on the pass?" (`get`), "why is table four slow?" (`describe`/`logs`).

## Why this matters here

Deployments are driven by GitHub Actions building an image and pushing it to GHCR, then the server applies the new version with `kubectl apply`/`kubectl rollout` — there's no Flux/GitOps now, so `kubectl` is exactly how "code lands on the server when you push to Git." It's also the standard tool, so the skills and examples you collect here transfer to any Kubernetes cluster you touch later.
