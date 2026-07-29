# Kubernetes-Lite Deploy

A capstone project demonstrating the full lifecycle of deploying and scaling
a microservice on a lightweight Kubernetes cluster: manifests, CI/CD,
autoscaling, and observability.

> **Scaling microservices is hard.** This project deploys a small Node.js
> service to a local "k8s-lite" cluster ([kind](https://kind.sigs.k8s.io/)),
> wires up a GitHub Actions pipeline that builds/pushes to Oracle Cloud's free
> container registry, and demonstrates both manual and autoscaler-driven
> scaling — with Prometheus/Grafana observability throughout.

See [`docs/architecture.md`](docs/architecture.md) for diagrams and design
rationale.

## Stack

- **App**: Node.js + Express, instrumented with `prom-client`
- **Container**: Docker (multi-stage, non-root, healthchecked)
- **Cluster**: kind (Kubernetes in Docker) — 1 control-plane + 2 worker nodes
- **CI/CD**: GitHub Actions (test → build → push → deploy → scale → smoke test)
- **Registry**: Oracle Cloud Infrastructure Registry (OCIR), free tier
- **Monitoring**: Prometheus + Grafana + Alertmanager (`kube-prometheus-stack`)

## Repo layout

```
.
├── app/                  # Express microservice + Dockerfile
├── k8s/                  # Namespace, Deployment, Service, HPA, Ingress (kustomize)
├── monitoring/           # Helm values, ServiceMonitor, Grafana dashboard JSON
├── scripts/              # setup / deploy / scale / load-test / teardown scripts
├── docs/architecture.md  # Architecture diagrams (Mermaid) and design notes
└── .github/workflows/    # CI/CD pipeline
```

## Prerequisites

- [Docker](https://docs.docker.com/get-docker/)
- [kind](https://kind.sigs.k8s.io/docs/user/quick-start/#installation)
- [kubectl](https://kubernetes.io/docs/tasks/tools/#kubectl)
- [Helm](https://helm.sh/docs/intro/install/) (only needed for the monitoring stack)
- Optional: [`hey`](https://github.com/rakyll/hey) for load testing (falls back
  to a `curl` loop if not installed)

## Quickstart (local demo)

```bash
# 1. Spin up the kind cluster (+ metrics-server, needed for HPA)
INSTALL_MONITORING=true ./scripts/setup-kind-cluster.sh

# 2. Build the image, load it into kind, and deploy the manifests
./scripts/deploy.sh

# 3. Check it's running
kubectl -n klite get pods
kubectl -n klite port-forward svc/klite-service 8080:80 &
curl http://localhost:8080/

# 4. Run the scaling demo (manual scale + HPA under load)
./scripts/scale-demo.sh

# 5. Tear everything down
./scripts/teardown.sh
```

### Accessing Grafana

```bash
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
# open http://localhost:3000  (user: admin / password: klite-admin — set in
# monitoring/prometheus-stack-values.yaml, change before any shared use)
```

Import `monitoring/grafana-dashboard.json` (Dashboards → New → Import) to see
request rate, p95 latency, ready-replica count, and per-pod CPU usage.

## Service endpoints

| Path | Purpose |
|---|---|
| `GET /` | Basic info response |
| `GET /healthz` | Liveness probe |
| `GET /readyz` | Readiness probe |
| `GET /work?n=<iterations>` | CPU-bound work, used to trigger HPA scale-up |
| `GET /metrics` | Prometheus scrape endpoint |

## CI/CD pipeline

`.github/workflows/ci-cd.yaml` runs on every push to `main`:

1. **test** — installs deps, runs `npm test`
2. **build-and-push** — builds the Docker image and pushes it to OCIR
3. **demo-deploy-kind** — spins up a kind cluster inside the CI runner,
   deploys the manifests, runs the manual scale up/down demo, and smoke-tests
   the endpoints
4. **deploy-oke** *(optional, off by default)* — deploys to a real Oracle
   Kubernetes Engine cluster if `ENABLE_OKE_DEPLOY` repo variable is `true`

### Required GitHub secrets/variables for OCIR/OKE

| Name | Type | Description |
|---|---|---|
| `OCIR_REGISTRY` | secret | e.g. `iad.ocir.io` (region-specific) |
| `OCIR_NAMESPACE` | secret | your OCI tenancy's object storage namespace |
| `OCIR_USERNAME` | secret | format `<tenancy-namespace>/<oci-username>` |
| `OCIR_AUTH_TOKEN` | secret | an OCI [auth token](https://docs.oracle.com/en-us/iaas/Content/Registry/Tasks/registrypushingimagesusingthedockercli.htm), not your console password |
| `OKE_KUBECONFIG` | secret | base64-encoded kubeconfig for an OKE cluster (only if deploying to real OKE) |
| `ENABLE_OKE_DEPLOY` | repo variable | set to `true` to enable the optional OKE deploy job |

If you don't want to provision real OCI infrastructure for the capstone, the
`demo-deploy-kind` job alone fully proves out the deploy/scale pipeline end
to end inside CI.

## What this demonstrates

- Writing production-shaped k8s manifests (probes, resource limits, rolling
  updates, non-root security context)
- Manual scaling (`kubectl scale`) vs. autoscaling (`HorizontalPodAutoscaler`)
- A complete CI/CD pipeline: test → containerize → push to a free-tier cloud
  registry → deploy → verify
- Application-level Prometheus instrumentation and Grafana visualization
- Clean local/CI parity: the same manifests and scripts run identically on a
  laptop and inside GitHub Actions

## License

MIT — see [LICENSE](LICENSE).
