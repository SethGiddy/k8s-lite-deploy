#!/usr/bin/env bash
# Sets up a local "Kubernetes-lite" cluster using kind, plus metrics-server
# (needed for the HPA demo) and, optionally, the kube-prometheus-stack.
set -euo pipefail

CLUSTER_NAME="${CLUSTER_NAME:-klite}"

command -v kind >/dev/null 2>&1 || { echo "kind is not installed. See https://kind.sigs.k8s.io/docs/user/quick-start/#installation"; exit 1; }
command -v kubectl >/dev/null 2>&1 || { echo "kubectl is not installed."; exit 1; }

echo "==> Creating kind cluster '${CLUSTER_NAME}' (if it doesn't already exist)"
if ! kind get clusters | grep -q "^${CLUSTER_NAME}$"; then
  kind create cluster --name "${CLUSTER_NAME}" --config "$(dirname "$0")/kind-config.yaml"
else
  echo "Cluster '${CLUSTER_NAME}' already exists, skipping creation."
fi

kubectl cluster-info --context "kind-${CLUSTER_NAME}"

echo "==> Installing metrics-server (required for HPA demo)"
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# kind's kubelet certs aren't signed for metrics-server's default TLS verification,
# so we patch it to allow insecure kubelet TLS in this local-only demo cluster.
kubectl patch deployment metrics-server -n kube-system --type='json' \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]' || true

echo "==> Waiting for metrics-server to become available"
kubectl -n kube-system rollout status deployment/metrics-server --timeout=120s

if [[ "${INSTALL_MONITORING:-false}" == "true" ]]; then
  echo "==> Installing kube-prometheus-stack via Helm"
  helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null
  helm repo update >/dev/null
  helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
    --namespace monitoring --create-namespace \
    -f "$(dirname "$0")/../monitoring/prometheus-stack-values.yaml"
fi

echo "==> Cluster '${CLUSTER_NAME}' is ready."
