# Wisecow on Kubernetes (AccuKnox DevOps Assessment)

My solution for the AccuKnox DevOps Trainee practical assessment.

## Problem Statement 1: Wisecow App

Containerized the Wisecow app from `nyrahul/wisecow`, added Kubernetes manifests with TLS via NGINX Ingress + cert-manager, and set up a GitHub Actions workflow for CI/CD.

### Files
- `wisecow.sh`: App server on port 4499. Added `Content-Type` and `Connection: close` headers so curl and the ingress handle responses properly.
- `Dockerfile`: Ubuntu 22.04 with `fortune-mod`, `cowsay`, and `netcat-openbsd`. Added `/usr/games` to `PATH` and switched to a non-root user.
- `k8s/namespace.yaml`: Creates the `wisecow` namespace.
- `k8s/deployment.yaml`: Runs 2 replicas with rolling updates, resource limits, and TCP readiness/liveness probes. Uses `ghcr.io/dracomoin/wisecow-accuknox-assessment:latest`.
- `k8s/service.yaml`: ClusterIP service mapping port 80 to 4499.
- `k8s/cluster-issuer.yaml`: cert-manager issuers (self-signed for local testing, Let's Encrypt for a public domain).
- `k8s/ingress-tls.yaml`: NGINX Ingress forcing HTTPS and terminating TLS with `wisecow-tls-secret`.
- `.github/workflows/ci-cd.yml`: Builds and pushes the image to GHCR on pushes to `main` (build-only on PRs). Also runs `kubectl apply` and rolls out the new image if the `KUBECONFIG_DATA` repo secret is set.

### Run locally
Build and test the container:
```bash
docker build -t wisecow:local .
docker run --rm -p 4499:4499 wisecow:local
curl 127.0.0.1:4499
```

Deploy to a local cluster (Kind/Minikube with NGINX Ingress and cert-manager installed):
```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/cluster-issuer.yaml
kubectl apply -f k8s/ingress-tls.yaml
```

Map `127.0.0.1 wisecow.local` in your hosts file (or port-forward the ingress) and test:
```bash
curl -k --resolve wisecow.local:443:127.0.0.1 wisecow.local
```

### Enabling auto-deploy (CD)
Add your base64-encoded kubeconfig as a GitHub secret named `KUBECONFIG_DATA`:
```bash
base64 -w 0 ~/.kube/config
```

## Problem Statement 2: Scripts

Picked objectives 1 and 4:

- **System health monitor** (`scripts/system_health_monitor.sh`): Checks CPU, memory, disk usage (excluding tmpfs), and process count. Logs alerts to stdout and `/tmp/system_health.log`. Thresholds can be overridden with env vars (`CPU_THRESHOLD`, `MEM_THRESHOLD`, `DISK_THRESHOLD`, `PROC_THRESHOLD`, `LOG_FILE`).
  ```bash
  chmod +x scripts/system_health_monitor.sh
  ./scripts/system_health_monitor.sh
  ```

- **App health checker** (`scripts/app_health_checker.py`): Hits one or more URLs, reports status (`UP` for 2xx/3xx, `DOWN` otherwise) and latency, and exits with `1` if anything is down.
  ```bash
  python3 scripts/app_health_checker.py localhost:4499
  ```

## Visibility
Left this repo public as requested in the Access Control section of the assessment. Happy to make it private and invite `nyrahul` if needed.
