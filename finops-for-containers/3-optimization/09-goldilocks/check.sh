#!/usr/bin/env bash
# Chapter 09 check. Run from finops-for-containers/: ./3-optimization/09-goldilocks/check.sh
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

kubectl get namespace goldilocks >/dev/null ||
  { echo "fail: namespace goldilocks not found, run terraform apply -var chapter=9" >&2; exit 1; }

teams="checkout search data platform"
proxy="/api/v1/namespaces/goldilocks/services/goldilocks-dashboard:80/proxy"

# Goldilocks makes one VPA per workload after it starts, and the recommender
# needs a few minutes of usage before it writes a target, so poll.
for _ in $(seq 30); do
  missing=""
  targets=""
  for t in $teams; do
    # Goldilocks puts the label source=goldilocks on every object that it makes.
    cpu=$(kubectl -n "$t" get verticalpodautoscalers -l source=goldilocks \
      -o jsonpath='{.items[0].status.recommendation.containerRecommendations[0].target.cpu}' 2>/dev/null || true)
    [ -n "$cpu" ] && targets="$targets $t=$cpu" || missing="$missing $t(no CPU target)"
  done
  notoff=$(kubectl get verticalpodautoscalers -A -o json 2>/dev/null |
    jq '[.items[] | select(.spec.updatePolicy.updateMode != "Off")] | length' 2>/dev/null || echo 1)
  # The JSON route does not depend on how the HTML links its assets behind the proxy.
  page=$(kubectl get --raw "$proxy/api/checkout" 2>/dev/null || true)
  if [ -z "$missing" ] && [ "$notoff" -eq 0 ] && grep -q checkout <<<"$page"; then
    total=$(kubectl get verticalpodautoscalers -A --no-headers | wc -l | tr -d ' ')
    echo "ok: Goldilocks VPA targets${targets}, $total VPA objects all in mode Off, dashboard lists checkout"
    exit 0
  fi
  sleep 10
done
echo "fail: want a Goldilocks CPU target in each team namespace, every VPA in mode Off, and checkout on the dashboard; got problems:${missing:- none} not-Off=${notoff:-?} dashboard=$([ -n "${page:-}" ] && echo answered || echo silent)" >&2
exit 1
