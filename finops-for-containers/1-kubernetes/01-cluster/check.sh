#!/usr/bin/env bash
# Chapter 01 check. Run from finops-for-containers/: ./1-kubernetes/01-cluster/check.sh
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

for _ in $(seq 30); do
  nodes=$(kubectl get nodes --no-headers 2>/dev/null || true)
  ready=$(grep -cw Ready <<<"$nodes" || true)
  cpu=$(kubectl get nodes -o jsonpath='{.items[0].status.allocatable.cpu}' 2>/dev/null || true)
  # allocatable CPU is "8" or a millicore form like "8000m"; compare in millicores.
  cores=$([[ $cpu == *m ]] && echo "${cpu%m}" || echo $(( ${cpu:-0} * 1000 )))
  if [ "$(wc -l <<<"$nodes")" -eq 1 ] && [ "$ready" -eq 1 ] && [ "$cores" -ge 8000 ]; then
    echo "ok: 1 node Ready, allocatable CPU $cpu"
    exit 0
  fi
  sleep 10
done
echo "fail: want 1 node Ready with allocatable CPU 8 or more, got ready=$ready cpu=${cpu:-none}" >&2
exit 1
