#!/usr/bin/env bash
# Chapter 08 check. Run from finops-for-containers/: ./3-optimization/08-vpa/check.sh
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

kubectl -n checkout get verticalpodautoscalers checkout >/dev/null ||
  { echo "fail: VPA checkout not found, run terraform apply -var chapter=8" >&2; exit 1; }

# The recommender needs a few minutes of usage before it writes a target, so poll.
for _ in $(seq 30); do
  # Quantity "587m" or "1" or "1500u": print millicores.
  target=$(kubectl -n checkout get verticalpodautoscalers checkout \
    -o jsonpath='{.status.recommendation.containerRecommendations[0].target.cpu}' 2>/dev/null |
    awk '/m$/ {print $0+0; next} /u$/ {print $0/1000; next} /^[0-9.]+$/ {print $0*1000}') || target=""
  pods=$(kubectl -n vpa get pods --no-headers 2>/dev/null | wc -l | tr -d ' ')
  req=$(kubectl -n checkout get pods -l app=checkout \
    -o jsonpath='{.items[0].spec.containers[0].resources.requests.cpu}' 2>/dev/null || true)
  if [ -n "$target" ] && [ "$pods" -eq 1 ] && [ "$req" = "1800m" ] &&
    awk -v t="$target" 'BEGIN{exit !(t > 0 && t < 1800)}'; then
    # 100 USD for each vCPU for a month (chapter 04).
    gap=$(awk -v t="$target" 'BEGIN{printf "%.0f", (1800 - t) / 1000 * 100}')
    echo "ok: VPA checkout target ${target}m CPU, request ${req}, gap ${gap} USD a month, $pods pod in namespace vpa"
    exit 0
  fi
  sleep 10
done
echo "fail: want a CPU target above 0 and below 1800m, 1 pod in namespace vpa, request 1800m; got target='${target:-}' pods=${pods:-0} request='${req:-}'" >&2
exit 1
