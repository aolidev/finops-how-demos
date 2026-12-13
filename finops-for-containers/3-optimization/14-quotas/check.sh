#!/usr/bin/env bash
# Chapter 14 check. Run from finops-for-containers/: ./3-optimization/14-quotas/check.sh
# It only reads, and sends server dry-runs, so it passes in mode Audit and in mode Deny of chapter 13.
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

teams="checkout search data platform"
price=100 # USD for one vCPU for a month (chapter 04)

# poll <function>: run it every 10 seconds, up to 5 minutes.
poll() { for _ in $(seq 30); do "$1" && return 0; sleep 10; done; return 1; }
proxy() { kubectl get --raw "/api/v1/namespaces/$1/services/$2/proxy/$3"; }

for t in $teams; do
  if ! { kubectl -n "$t" get resourcequota team-quota && kubectl -n "$t" get limitrange team-defaults; } >/dev/null 2>&1; then
    echo "fail: ResourceQuota team-quota or LimitRange team-defaults not found in $t, run terraform apply -var chapter=14" >&2
    exit 1
  fi
done
echo "ok: team-quota and team-defaults exist in 4 namespaces"

# The quota controller fills status.used a few seconds after the quota is made.
used() { [ "$(kubectl -n checkout get resourcequota team-quota -o jsonpath='{.status.used.requests\.cpu}')" = 1800m ]; }
poll used || { echo "fail: checkout requests.cpu used is not 1800m after 5 minutes" >&2; exit 1; }
hard=$(kubectl -n checkout get resourcequota team-quota -o jsonpath='{.status.hard.requests\.cpu}')
[ "$hard" = 2 ] || { echo "fail: checkout requests.cpu hard is '$hard', want 2" >&2; exit 1; }
echo "ok: checkout requests.cpu used 1800m, hard $hard"

# A server dry-run runs admission, quota included, and stores nothing.
probe() { kubectl -n "$1" run probe --image=busybox:1.37.0 --dry-run=server "${@:2}" 2>&1; }
big='{"spec":{"containers":[{"name":"probe","image":"busybox:1.37.0","resources":{"requests":{"cpu":"500m","memory":"8Mi"}}}]}}'
out=$(probe checkout -o name --labels=team=checkout --overrides="$big") &&
  { echo "fail: a probe of 500m in checkout was accepted, the quota should refuse it: $out" >&2; exit 1; }
grep -q "exceeded quota" <<<"$out" || { echo "fail: the refusal does not say 'exceeded quota': $out" >&2; exit 1; }
echo "ok: a pod of 500m in checkout is refused: $(grep -o 'exceeded quota[^"]*' <<<"$out" | head -1)"

out=$(probe data -o json --labels=team=data) || { echo "fail: a pod with a label and no resources was refused in data: $out" >&2; exit 1; }
cpu=$(jq -r '.spec.containers[0].resources.requests.cpu' <<<"$out")
[ "$cpu" = 50m ] || { echo "fail: a pod with no resources got a CPU request of '$cpu' in data, want 50m" >&2; exit 1; }
echo "ok: a pod with no resources in data gets a CPU request of 50m from the LimitRange"

# kube_resourcequota is exported by kube-state-metrics. OpenCost exports some kube_* series too (Trap 2): filter on job.
q='kube_resourcequota{type="hard",resource="requests.cpu",namespace="checkout",job="kubernetes-service-endpoints"}'
series() {
  proxy prometheus-system prometheus-server:80 "api/v1/query?query=$(jq -rn --arg q "$q" '$q|@uri')" 2>/dev/null |
    jq -e '.data.result | length == 1 and (.[0].value[1] | tonumber) == 2' >/dev/null
}
poll series || { echo "fail: Prometheus has no series $q with value 2 after 5 minutes" >&2; exit 1; }
echo "ok: Prometheus has $q = 2"

for t in $teams; do
  cores=$(kubectl -n "$t" get resourcequota team-quota -o json |
    jq -r '.status.hard["requests.cpu"] | if endswith("m") then (rtrimstr("m") | tonumber) / 1000 else tonumber end')
  echo "ok: cost ceiling of $t: $(jq -n --argjson c "$cores" --argjson p "$price" '$c * $p') USD a month ($cores vCPU x $price)"
done
