# KEDA (+ HTTP add-on)

## What it is (beginner)

KEDA (Kubernetes Event-Driven Autoscaler) is a **CNCF** (open-source, industry-standard) autoscaler for Kubernetes. It watches for *work* (HTTP requests, queue messages, cron, metrics) and scales your app's replicas up and down — including all the way to **zero** when there's nothing to do.

This is the piece that turns "a container in a Deployment" into "a function that costs nothing while idle."

## What it does here

- **Scales a `Deployment` to 0 replicas** when there's no traffic → idle = no pod = no RAM.
- **Scales back up** when an HTTP request (or event) arrives.
- The **HTTP add-on** is what enables "scale-to-zero on web requests" specifically — KEDA core handles event sources (queues/cron/metrics), the HTTP add-on adds an `HTTPScaledObject` + interceptor for HTTP.

## Key concepts

- **ScaledObject / HTTPScaledObject** — the manifest that declares "scale this Deployment between min and max replicas."
- **`min: 0`** — the key setting: allow zero replicas when idle.
- **Interceptor** — the HTTP add-on's small proxy that admits the first request and triggers scale-up.

## Beginner's mental model

KEDA is the *motion-detector + power strip*: when a room (endpoint) is empty, it switches off the appliance (0 pods); the moment someone walks in (a request), it powers it back on.

## Why this matters here

This reconciles the two goals:
- **"Functions, not always-on containers"** — you write an ordinary Deployment, but KEDA gives it function-like scale-to-zero.
- **"Don't waste RAM on 8 GB"** — idle functions use **zero** pods, so their RAM is released.

It was chosen over **Knative** (also scale-to-zero, but Knative's docs require ~6 GB for a single node — too heavy for this 8 GB box) and over **faasd** (abandoned — unstable).

## Note

KEDA scales *Deployments*, not a dedicated "function" object like Knative's `ksvc`. The tradeoff is a KEDA `Deployment` + `HTTPScaledObject` instead of one `ksvc` — but you keep the actual benefit (scale-to-zero) with a lighter footprint.
