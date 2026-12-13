#!/usr/bin/env bash
# Chapter 10 check. Run from finops-for-containers/: ./3-optimization/10-hpa/check.sh
# It drives the demo: load 0 -> 1 -> 0, and the HPA adds replicas to web (C10).
# If this script is killed with kill -9, turn the load off by hand:
#   kubectl -n hpa-demo scale deployment load --replicas=0
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

k() { kubectl -n hpa-demo "$@"; }

k get hpa web >/dev/null ||
  { echo "fail: HPA web not found, run terraform apply -var chapter=10" >&2; exit 1; }

hpa() { k get hpa web -o jsonpath="$1"; }
# The HPA fills this field only when metrics-server (chapter 07) answers for the pods of web.
util() { hpa '{.status.currentMetrics[0].resource.current.averageUtilization}'; }
metric() { [ -n "$(util)" ]; }
replicas() { hpa '{.status.currentReplicas}'; }
one() { [ "$(replicas)" = 1 ]; }
scaled() { [ "$(replicas)" -ge 2 ] 2>/dev/null; }
# poll <function>: run it every 10 seconds, up to 5 minutes.
poll() { for _ in $(seq 30); do "$1" && return 0; sleep 10; done; return 1; }

# Step 1 of C10: remember the load, and put it back on exit.
load=$(k get deployment load -o jsonpath='{.spec.replicas}')
trap 'k scale deployment load --replicas="$load" >/dev/null' EXIT

poll metric || { echo "fail: HPA web reports no CPU metric after 5 minutes, check chapter 07 (kubectl top pods -n hpa-demo)" >&2; exit 1; }
echo "ok: HPA web reads CPU: $(util)% of the request, $(replicas) replica"

# A rerun within the scale-down window starts above 1 replica: wait, so the scale-up below is caused by this run.
k scale deployment load --replicas=0 >/dev/null
poll one || { echo "fail: web did not go back to 1 replica in 5 minutes (now $(replicas))" >&2; exit 1; }
k scale deployment load --replicas=1 >/dev/null
start=$SECONDS
poll scaled || { echo "fail: HPA web has $(replicas) replica 5 minutes after the load started (CPU $(util)%)" >&2; exit 1; }
echo "ok: load on, web scaled 1 -> $(replicas) replicas after $((SECONDS - start))s (CPU $(util)% of the request)"

k scale deployment load --replicas=0 >/dev/null
echo "ok: load back at 0; web goes back to 1 replica about 1 to 2 minutes later (see the README)"
