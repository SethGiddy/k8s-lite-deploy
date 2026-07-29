#!/usr/bin/env bash
# Tears down the demo: removes the app + monitoring stack and deletes the kind cluster.
set -euo pipefail

CLUSTER_NAME="${CLUSTER_NAME:-klite}"

echo "==> Deleting kind cluster '${CLUSTER_NAME}'"
kind delete cluster --name "${CLUSTER_NAME}"
echo "==> Done."
