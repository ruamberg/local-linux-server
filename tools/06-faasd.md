# faasd

## What it is (beginner)

`faasd` is a **function runtime**: it hosts small pieces of code ("functions") that run only when called, then shut down — a technique called **scale-to-zero**. It's the project's core for running "serverless"-style apps.

It's made by OpenFaaS, but this is the **container-native** edition: a single Go program that runs functions directly on `containerd`, without Kubernetes or Docker.

## What it does here

- Receives requests and starts functions on demand.
- **Scales functions to zero** when idle (that's the memory-saving goal — idle functions release their RAM).
- Cold-starts a function when the next request arrives.

## Key concepts

- **Function** — a small, single-purpose program.
- **Gateway** — faasd's front door: receives requests and routes them.
- **Scale-to-zero** — when a function is idle for X minutes, it's stopped entirely (0 running copies); the next request starts it again.
- **Cold start** — the delay when a stopped function has to start up to serve a request.

## Key facts

```sh
# enable scale-to-zero on a function (label)
com.openfaas.scale.zero=true

# global idle settings live in /var/lib/faasd/docker-compose.yaml:
#   faas-idler:      inactivity_duration=10m, reconcile_interval=5m
#   gateway probes:  probe_interval=100ms, probe_count=100
```

## Beginner's mental model

faasd is the *concierge + on-call workers*. The concierge (gateway) answers the door and, when a task comes in, wakes up a sleeping worker (starts a function container). When work stops, the workers go back to sleep (scale to zero) so they don't waste salary (RAM).

## Why this matters here

On 8 GB, idle memory is the enemy. faasd's scale-to-zero is the single biggest lever for keeping memory free — chosen over Kubernetes precisely because a full cluster would permanently consume RAM that faasd returns to you when idle.

## Licensing (important)

faasd CE is **not** open source. Only third-party contributions are MIT; OpenFaaS Ltd's code is under a **personal-use EULA**. Section 2.2 permits use "by an individual for personal, non-commercial projects" — which this homelab is. No warranty/support/redistribution. See the `faasd` `EULA.md` for details.
