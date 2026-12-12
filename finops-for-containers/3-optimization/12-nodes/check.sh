#!/usr/bin/env bash
# Chapter 12 check. Run from finops-for-containers/: ./3-optimization/12-nodes/check.sh
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

# The call goes through the API server proxy. No port-forward.
promql() { kubectl get --raw "/api/v1/namespaces/prometheus-system/services/prometheus-server:80/proxy/api/v1/query?query=$(jq -rn --arg q "$1" '$q|@uri')"; }

# The node turns Ready a few seconds after the apply. OpenCost prices it after the next scrape.
node="" cpu="" ready="" price="" stray=""
for _ in $(seq 30); do
  node=$(kubectl get nodes -l type=kwok -o jsonpath='{.items[0].metadata.name}' 2>/dev/null) || node=""
  if [ -n "$node" ]; then
    ready=$(kubectl get node "$node" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}') || ready=""
    cpu=$(kubectl get node "$node" -o jsonpath='{.status.allocatable.cpu}') || cpu=""
    # Only DaemonSet pods (kindnet, kube-proxy, node-exporter) may run here. They tolerate every taint.
    stray=$(kubectl get pods -A --field-selector "spec.nodeName=$node" -o json |
      jq -r '[.items[] | select(([.metadata.ownerReferences[]?.kind] | index("DaemonSet")) | not) | .metadata.namespace + "/" + .metadata.name] | join(" ")') || stray="?"
    price=$(promql "node_cpu_hourly_cost{job=\"opencost\",node=\"$node\"}" 2>/dev/null |
      jq -r '.data.result[0].value[1] // empty') || price=""
    # 0.137 USD per core-hour (chapter 04), within 1%.
    if [ "$ready" = True ] && [ "$cpu" = 4 ] && [ -z "$stray" ] && [ -n "$price" ] &&
      awk -v p="$price" 'BEGIN{exit !(p >= 0.13563 && p <= 0.13837)}'; then
      echo "ok: $node is Ready with $cpu allocatable CPUs, no team or service pod on it, OpenCost prices a core-hour at $price USD"
      exit 0
    fi
  fi
  sleep 10
done
[ -n "$node" ] || { echo "fail: no node with type=kwok, run terraform apply -var chapter=12" >&2; exit 1; }
echo "fail: want $node Ready=True, 4 allocatable CPUs, no pod except DaemonSet pods, and node_cpu_hourly_cost 0.137; got ready='$ready' cpu='$cpu' stray='$stray' price='$price'" >&2
exit 1
