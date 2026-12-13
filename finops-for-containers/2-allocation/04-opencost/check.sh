#!/usr/bin/env bash
# Chapter 04 check. Run from finops-for-containers/: ./2-allocation/04-opencost/check.sh
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

kubectl -n opencost get service opencost >/dev/null ||
  { echo "fail: service opencost not found, run terraform apply -var chapter=4" >&2; exit 1; }

# Both calls go through the API server proxy. No port-forward.
proxy() { kubectl get --raw "/api/v1/namespaces/$1/services/$2/proxy/$3"; }
promql() { proxy prometheus-system prometheus-server:80 "api/v1/query?query=$(jq -rn --arg q "$1" '$q|@uri')"; }

# The API is empty or negative in the first minutes, so a row that is not sane counts as not ready.
# It rounds costs to 5 decimals: below 0.01 USD the rounding alone moves the ratio by more than 1%.
# On a fresh cluster the first good row came 3 to 7 minutes after the apply (REC-2068). Wait up to 10.
for _ in $(seq 60); do
  row=$(proxy opencost opencost:9003 'allocation/compute?window=30m&aggregate=label:team' 2>/dev/null |
    jq -r '.data[0].checkout // empty | select(.cpuCoreHours > 0 and .cpuCost >= 0.01) | "\(.cpuCoreRequestAverage) \(.cpuCost / .cpuCoreHours)"') || row=""
  labels=$(promql 'kube_pod_labels{job="opencost"}' 2>/dev/null | jq '.data.result | length') || labels=0
  # 0.137 USD per core-hour, within 1%.
  if [ -n "$row" ] && [ "${labels:-0}" -ge 1 ] &&
    awk '{exit !($1 >= 1.7 && $1 <= 1.9 && $2 >= 0.13563 && $2 <= 0.13837)}' <<<"$row"; then
    echo "ok: checkout CPU request average and price per core-hour: $row, $labels kube_pod_labels series from opencost"
    exit 0
  fi
  sleep 10
done
echo "fail: want checkout request average 1.7-1.9 and cost/core-hour 0.137, and kube_pod_labels{job=\"opencost\"}; got row='${row:-}' labels=${labels:-0}" >&2
exit 1
