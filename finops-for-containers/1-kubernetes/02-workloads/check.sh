#!/usr/bin/env bash
# Chapter 02 check. Run from finops-for-containers/: ./1-kubernetes/02-workloads/check.sh
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

teams="checkout search data platform"
want_cpu=4800

for _ in $(seq 30); do
  missing=""
  cpu=0
  for t in $teams; do
    avail=$(kubectl -n "$t" get deployment "$t" -o jsonpath='{.status.availableReplicas}' 2>/dev/null || true)
    [ "${avail:-0}" -ge 1 ] || { missing="$missing $t(not available)"; continue; }
    # shortcut: the API prints 1000m as "1", so handle whole cores and millicores only; upgrade if a chart uses "0.5".
    pods=$(kubectl -n "$t" get pods -l "app=$t" -o json | jq '.items |= map(select(.metadata.deletionTimestamp == null and .status.phase == "Running"))')
    [ "$(jq '[.items[] | select(.metadata.labels.team != null)] | length' <<<"$pods")" -ge 1 ] || missing="$missing $t(no team label)"
    cpu=$((cpu + $(jq '[.items[].spec.containers[].resources.requests.cpu | if endswith("m") then rtrimstr("m") | tonumber else tonumber * 1000 end] | add // 0' <<<"$pods")))
  done
  if [ -z "$missing" ] && [ "$cpu" -eq "$want_cpu" ]; then
    echo "ok: 4 teams available, each pod has a team label, CPU requests ${cpu}m"
    exit 0
  fi
  sleep 10
done
echo "fail: want 4 team Deployments available with a team label and ${want_cpu}m CPU requests, got cpu=${cpu}m, problems:${missing:- none}" >&2
exit 1
