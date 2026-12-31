# AccuKnox DevOps Trainee Practical Assessment — Wisecow on Kubernetes

This repository contains the complete solution for both problem statements of the AccuKnox DevOps Trainee Practical Assessment.

## Problem Statement 1: Wisecow on Kubernetes (CI/CD + TLS)

### Structure
- `wisecow.sh` — Original Wisecow HTTP server listening on port `4499` (minor HTTP header fix: `Content-Type` and `Connection: close` so browsers and curl/Ingress parse responses cleanly).
- `Dockerfile` — Ubuntu 22.04 image installing `fortune-mod`, `cowsay`, and `netcat-openbsd`, with `/usr/games` on `PATH`, running as a non-root user.
- `k8s/`
  - `namespace.yaml` — Dedicated `wisecow` namespace.
  - `deployment.yaml` — 2 replicas, rolling updates, CPU/memory requests & limits, TCP liveness/readiness probes.
  - `service.yaml` — `ClusterIP` service exposing port `80` → container port `4499`.
  - `cluster-issuer.yaml` — `cert-manager` issuers (`letsencrypt-prod` for real domains and `selfsigned-issuer` for local Kind/Minikube testing).
  - `ingress-tls.yaml` — NGINX Ingress with HTTPS redirect and TLS termination (`wisecow-tls-secret`).
- `.github/workflows/ci-cd.yml`
  - **CI**: Builds and pushes the Docker image to GitHub Container Registry (`ghcr.io/<owner>/<repo>`) on pushes to `main` (and runs a build check on PRs).
  - **CD (Challenge Goal)**: Updates the Kubernetes deployment when `KUBECONFIG_DATA` is configured as a base64-encoded repository secret.

### Quick Start (Local Kind / Minikube)
1. Replace `<GITHUB_USERNAME>` in `k8s/deployment.yaml` with your GitHub username (lowercase).
2. Build and test locally:
   ```bash
   docker build -t wisecow:local .
   docker run --rm -p 4499:4499 wisecow:local
   curl http://127.0.0.1:4499
   ```
3. Install NGINX Ingress Controller and `cert-manager`, then apply manifests:
   ```bash
   kubectl apply -f k8s/namespace.yaml
   kubectl apply -f k8s/deployment.yaml
   kubectl apply -f k8s/service.yaml
   kubectl apply -f k8s/cluster-issuer.yaml
   kubectl apply -f k8s/ingress-tls.yaml
   ```
4. Add `127.0.0.1 wisecow.local` to `/etc/hosts` (or port-forward the ingress controller) and test TLS:
   ```bash
   curl -k https://wisecow.local
   ```

### Setting up GitHub Actions CD
Encode your kubeconfig and save it as a GitHub Actions secret named `KUBECONFIG_DATA`:
```bash
base64 -w 0 ~/.kube/config
```
(On macOS: `base64 -i ~/.kube/config | tr -d '\n'`)

## Problem Statement 2: Automation Scripts

### 1. System Health Monitoring Script (`scripts/system_health_monitor.sh`)
Checks CPU usage, memory usage, disk utilization across non-tmpfs mounts, and total running processes (printing top CPU processes on alert). Logs to stdout and `/tmp/system_health.log` (override with `CPU_THRESHOLD`, `MEM_THRESHOLD`, `DISK_THRESHOLD`, `PROC_THRESHOLD`, `LOG_FILE`).
```bash
chmod +x scripts/system_health_monitor.sh
./scripts/system_health_monitor.sh
```

### 4. Application Health Checker (`scripts/app_health_checker.py`)
Checks one or more HTTP/HTTPS endpoints, measures latency, classifies each as `UP` (HTTP 2xx/3xx) or `DOWN` (4xx/5xx/connection errors), and exits with code `1` if any endpoint is down.
```bash
python3 scripts/app_health_checker.py http://127.0.0.1:4499 https://wisecow.local
```
