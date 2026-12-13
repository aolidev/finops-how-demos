#!/usr/bin/env bash
# Chapter 07 check. Run from finops-for-containers/: ./3-optimization/07-metrics-server/check.sh
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

kubectl get apiservice v1beta1.metrics.k8s.io >/dev/null ||
  { echo "fail: APIService v1beta1.metrics.k8s.io not found, run terraform apply -var chapter=7" >&2; exit 1; }

# The first scrape comes about 20 to 60 seconds after the pod is Ready, so poll.
for _ in $(seq 30); do
  avail=$(kubectl get apiservice v1beta1.metrics.k8s.io -o jsonpath='{.status.conditions[?(@.type=="Available")].status}' 2>/dev/null || true)
  nodes=$(kubectl get --raw /apis/metrics.k8s.io/v1beta1/nodes 2>/dev/null | jq '.items | length' 2>/dev/null || echo 0)
  # The API prints CPU usage in nanocores ("123456n"), microcores ("u") or millicores ("m").
  cpu=$(kubectl get --raw /apis/metrics.k8s.io/v1beta1/namespaces/checkout/pods 2>/dev/null |
    jq '[.items[].containers[].usage.cpu | if endswith("n") then rtrimstr("n") | tonumber / 1000000 elif endswith("u") then rtrimstr("u") | tonumber / 1000 elif endswith("m") then rtrimstr("m") | tonumber else tonumber * 1000 end] | add // 0 | floor' 2>/dev/null || echo 0)
  if [ "${avail:-}" = "True" ] && [ "${nodes:-0}" -eq 1 ] && awk -v c="$cpu" 'BEGIN{exit !(c > 100)}'; then
    echo "ok: APIService Available, $nodes node in the metrics API, checkout uses ${cpu}m CPU"
    exit 0
  fi
  sleep 10
done
echo "fail: want APIService Available=True, 1 node, checkout CPU usage above 100m; got available=${avail:-none} nodes=${nodes:-0} cpu=${cpu:-0}m" >&2
exit 1
