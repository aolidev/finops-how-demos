#!/usr/bin/env bash
# Chapter 11 check. Run from finops-for-containers/: ./3-optimization/11-keda/check.sh
# It drives the demo: queue 0 -> 2 -> 0, and the worker follows (C10).
# If this script is killed with kill -9, turn the load off by hand:
#   kubectl -n keda-demo scale deployment queue --replicas=0
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

k() { kubectl -n keda-demo "$@"; }

k get scaledobjects.keda.sh worker >/dev/null ||
  { echo "fail: ScaledObject worker not found, run terraform apply -var chapter=11" >&2; exit 1; }

ready() { [ "$(k get scaledobjects.keda.sh worker -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')" = True ]; }
spec() { k get deployment worker -o jsonpath='{.spec.replicas}'; }
running() { k get deployment worker -o jsonpath='{.status.readyReplicas}'; }
asleep() { [ "$(spec)" = 0 ] && [ -z "$(k get pods -l app=worker -o name)" ]; }
awake() { [ "$(running || true)" -ge 1 ] 2>/dev/null; }
full() { [ "$(running || true)" = 2 ]; }
# poll <function>: run it every 10 seconds, up to 5 minutes.
poll() { for _ in $(seq 30); do "$1" && return 0; sleep 10; done; return 1; }

# Step 1 of C10: remember the queue, and put it back on exit.
queue=$(k get deployment queue -o jsonpath='{.spec.replicas}')
trap 'k scale deployment queue --replicas="$queue" >/dev/null' EXIT

poll ready || { echo "fail: ScaledObject worker is not Ready after 5 minutes" >&2; exit 1; }

# With nothing in the queue the worker is at zero.
k scale deployment queue --replicas=0 >/dev/null
poll asleep || { echo "fail: worker is not at 0 replicas after 5 minutes (spec=$(spec))" >&2; exit 1; }
echo "ok: queue 0, worker at 0 replicas and no pod"

# Two messages: KEDA wakes the worker (0 -> 1), the HPA that KEDA made adds the second.
k scale deployment queue --replicas=2 >/dev/null
start=$SECONDS
poll awake || { echo "fail: worker has no ready replica 5 minutes after queue=2" >&2; exit 1; }
up=$((SECONDS - start))
poll full || { echo "fail: worker did not reach 2 ready replicas for queue=2 (ready=$(running))" >&2; exit 1; }
echo "ok: queue 2, worker 0 -> 1 ready after ${up}s, 2 ready after $((SECONDS - start))s"

k scale deployment queue --replicas=0 >/dev/null
echo "ok: queue back at 0; the worker goes to 0 after the cooldown (see the README)"
