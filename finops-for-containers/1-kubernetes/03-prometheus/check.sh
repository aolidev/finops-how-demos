#!/usr/bin/env bash
# Chapter 03 check. Run from finops-for-containers/: ./1-kubernetes/03-prometheus/check.sh
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

kubectl -n prometheus-system get service prometheus-server >/dev/null ||
  { echo "fail: service prometheus-server not found, run terraform apply -var chapter=3" >&2; exit 1; }

# Run a PromQL query through the API server proxy. No port-forward.
query() {
  kubectl get --raw "/api/v1/namespaces/prometheus-system/services/prometheus-server:80/proxy/api/v1/query?query=$(jq -rn --arg q "$1" '$q|@uri')"
}

for _ in $(seq 30); do
  up=$(query 'up{job="kubernetes-nodes-cadvisor"}' 2>/dev/null | jq -r '.data.result[0].value[1] // "none"') || up=none
  series=$(query 'kube_pod_container_resource_requests{job="kubernetes-service-endpoints"}' 2>/dev/null | jq '.data.result | length') || series=0
  if [ "$up" = "1" ] && [ "$series" -ge 1 ]; then
    echo "ok: cadvisor up, $series request series"
    exit 0
  fi
  sleep 10
done
echo "fail: want up{job=kubernetes-nodes-cadvisor}=1 and request series, got up=$up series=$series" >&2
exit 1
