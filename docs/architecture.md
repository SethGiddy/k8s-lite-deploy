# Architecture

![Kubernetes-Lite Deploy pipeline architecture](./architecture-diagram.svg)

## System overview

```mermaid
flowchart LR
    Dev[Developer] -->|git push| GH[GitHub Repo]
    GH -->|triggers| GA[GitHub Actions CI/CD]

    subgraph CI[GitHub Actions Pipeline]
        direction TB
        T[Test: npm test] --> B[Build Docker image]
        B --> P[Push to OCIR]
        P --> D1[Deploy to kind cluster in CI]
        P -.optional.-> D2[Deploy to OKE]
    end

    GA --> CI

    P -->|image push| OCIR[(Oracle Cloud Infrastructure Registry)]

    subgraph K8s[Kubernetes-lite cluster - kind]
        direction TB
        Ingress[Ingress / Service] --> Pods[klite-service Pods x2-8]
        HPA[HorizontalPodAutoscaler] -.scales.-> Pods
        Pods -->|/metrics| Prom[Prometheus]
        Prom --> Graf[Grafana Dashboards]
        Prom --> AM[Alertmanager]
    end

    D1 --> K8s
    D2 -.-> OKE[(Oracle Kubernetes Engine - optional)]
    OCIR --> OKE
```

## Request flow

```mermaid
sequenceDiagram
    participant U as User / Load test
    participant I as Ingress / Service
    participant P as klite-service Pod
    participant Pr as Prometheus

    U->>I: HTTP GET /work
    I->>P: forward request
    P->>P: simulate CPU-bound work
    P-->>I: JSON response
    I-->>U: JSON response
    Pr->>P: scrape /metrics every 15s
    Pr->>Pr: evaluate HPA-relevant CPU metrics
```

## Component summary

| Layer | Technology | Purpose |
|---|---|---|
| App | Node.js (Express) + `prom-client` | Demo microservice exposing `/`, `/healthz`, `/readyz`, `/work`, `/metrics` |
| Container | Docker (multi-stage, non-root) | Small, secure runtime image |
| Cluster | kind (Kubernetes in Docker) | Lightweight local "k8s-lite" cluster; 1 control-plane + 2 workers |
| Orchestration | Deployment, Service, HPA, Ingress, ConfigMap | Standard k8s primitives for rollout, scaling, and traffic routing |
| CI/CD | GitHub Actions | Test → build → push to OCIR → deploy → scale-demo → smoke test |
| Registry | Oracle Cloud Infrastructure Registry (OCIR) | Free-tier container registry |
| Optional prod target | Oracle Kubernetes Engine (OKE) | Free-tier managed Kubernetes, toggled via repo variable |
| Monitoring | kube-prometheus-stack (Prometheus + Grafana + Alertmanager) | Metrics scraping, dashboards, alerting |

## Design decisions

- **kind over minikube/k3s**: runs entirely in Docker, spins up in CI in under a
  minute, and needs no VM/hypervisor — a good fit for a "lite" cluster that
  also has to boot inside a GitHub Actions runner.
- **Oracle Cloud Free Tier for the registry**: OCIR has a genuinely free tier
  (no time limit) suitable for a capstone project's container images. OKE
  deploy is wired up but gated behind a repo variable so the pipeline works
  end-to-end even without provisioning real cloud infrastructure.
- **HPA on CPU utilization**: simplest, most demonstrable scaling signal;
  the `/work` endpoint gives you an easy lever to generate the load needed to
  trigger it live during a demo.
- **Rolling updates with `maxUnavailable: 0`**: guarantees zero-downtime
  deploys during the capstone demo.
