#!/usr/bin/env bash
# Builds the service image, loads it into the local kind cluster, and applies
# the Kubernetes manifests via kustomize.
set -euo pipefail

CLUSTER_NAME="${CLUSTER_NAME:-klite}"
IMAGE_TAG="${IMAGE_TAG:-klite-service:latest}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "==> Building Docker image ${IMAGE_TAG}"
docker build -t "${IMAGE_TAG}" "${ROOT_DIR}/app"

echo "==> Loading image into kind cluster '${CLUSTER_NAME}'"
kind load docker-image "${IMAGE_TAG}" --name "${CLUSTER_NAME}"

echo "==> Applying manifests with kustomize"
sed -i.bak "s#image: klite-service:latest#image: ${IMAGE_TAG}#" "${ROOT_DIR}/k8s/deployment.yaml"
kubectl apply -k "${ROOT_DIR}/k8s"
mv "${ROOT_DIR}/k8s/deployment.yaml.bak" "${ROOT_DIR}/k8s/deployment.yaml" # restore placeholder for git

echo "==> Waiting for rollout to finish"
kubectl -n klite rollout status deployment/klite-service --timeout=120s

echo "==> Done. Port-forward with:"
echo "    kubectl -n klite port-forward svc/klite-service 8080:80"