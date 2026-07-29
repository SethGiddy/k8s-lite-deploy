#!/usr/bin/env bash
# Demonstrates both manual scaling and HPA-driven autoscaling.
set -euo pipefail

NAMESPACE="klite"
DEPLOYMENT="klite-service"

echo "==> Current state"
kubectl -n "${NAMESPACE}" get deployment "${DEPLOYMENT}"
kubectl -n "${NAMESPACE}" get pods -l app="${DEPLOYMENT}"

echo
echo "==> Manual scale-up to 4 replicas"
kubectl -n "${NAMESPACE}" scale deployment/"${DEPLOYMENT}" --replicas=4
kubectl -n "${NAMESPACE}" rollout status deployment/"${DEPLOYMENT}" --timeout=60s
kubectl -n "${NAMESPACE}" get pods -l app="${DEPLOYMENT}"

echo
echo "==> Manual scale-down back to 2 replicas"
kubectl -n "${NAMESPACE}" scale deployment/"${DEPLOYMENT}" --replicas=2
kubectl -n "${NAMESPACE}" rollout status deployment/"${DEPLOYMENT}" --timeout=60s

echo
echo "==> Applying the HorizontalPodAutoscaler (if not already applied)"
kubectl apply -f "$(dirname "$0")/../k8s/hpa.yaml"

echo
echo "==> Watch the HPA react to load in another terminal with:"
echo "    kubectl -n ${NAMESPACE} get hpa ${DEPLOYMENT} --watch"
echo
echo "==> Generating CPU load against the /work endpoint for ~90s..."
echo "    (requires the service to be reachable, e.g. via port-forward or ingress)"
"$(dirname "$0")/load-test.sh"
