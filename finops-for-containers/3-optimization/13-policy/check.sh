#!/usr/bin/env bash
# Chapter 13 check. Run from finops-for-containers/: ./3-optimization/13-policy/check.sh
# It takes no argument. It reads the action (Audit or Deny) from the policies, and the owner of orphan
# from its Deployment, and checks what is true for that pair. It only reads, and sends server dry-runs.
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"
# export hides a failed terraform output; without this guard kubectl falls back to ~/.kube/config.
[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }

kubectl get validatingpolicies.policies.kyverno.io require-team-label require-requests >/dev/null ||
  { echo "fail: ValidatingPolicy objects not found, run terraform apply -var chapter=13" >&2; exit 1; }

# poll <function>: run it every 10 seconds, up to 5 minutes.
poll() { for _ in $(seq 30); do "$1" && return 0; sleep 10; done; return 1; }
proxy() { kubectl get --raw "/api/v1/namespaces/$1/services/$2/proxy/$3"; }

admission() { [ "$(kubectl -n kyverno get deployment kyverno-admission-controller -o jsonpath='{.status.availableReplicas}')" -ge 1 ] 2>/dev/null; }
poll admission || { echo "fail: kyverno-admission-controller is not available after 5 minutes" >&2; exit 1; }
echo "ok: admission controller available"

for p in require-team-label require-requests; do
  ready() { [ "$(kubectl get validatingpolicies.policies.kyverno.io "$p" -o jsonpath='{.status.conditionStatus.ready}')" = true ]; }
  poll ready || { echo "fail: policy $p is not ready after 5 minutes" >&2; exit 1; }
done
echo "ok: both policies are ready"

action=$(kubectl get validatingpolicies.policies.kyverno.io require-team-label -o jsonpath='{.spec.validationActions[0]}')
owner=$(kubectl -n policy-demo get deployment orphan -o jsonpath='{.spec.template.metadata.labels.team}' 2>/dev/null) ||
  { echo "fail: Deployment orphan not found in policy-demo (in mode Deny, orphan needs -var orphan_team=<team> first)" >&2; exit 1; }
echo "ok: action $action, orphan owner '${owner:-none}'"

# The report of a pod of orphan lists each policy once, as fail or pass.
results() {
  kubectl -n policy-demo get policyreports.wgpolicyk8s.io -o json |
    jq -r --arg r "$1" '[.items[] | select(.scope.kind == "Pod" and (.scope.name | startswith("orphan-"))) | .results[]? | select(.result == $r) | .policy] | unique | length'
}
if [ -z "$owner" ]; then
  report() { [ "$(results fail)" = 2 ]; }
  want="a fail result under each policy"
else
  report() { [ "$(results fail)" = 0 ] && [ "$(results pass)" = 2 ]; }
  want="no fail result and a pass under each policy"
fi
start=$SECONDS
poll report || { echo "fail: the policy report of orphan has no ${want} after 5 minutes" >&2; exit 1; }
echo "ok: report of orphan has ${want} (found after $((SECONDS - start))s)"

# A server dry-run runs admission and stores nothing.
probe() { kubectl -n "$1" run probe --image=busybox:1.37.0 --dry-run=server -o name "${@:2}" 2>&1; }
good='{"spec":{"containers":[{"name":"probe","image":"busybox:1.37.0","resources":{"requests":{"cpu":"10m","memory":"8Mi"}}}]}}'
nolabel_out=$(probe policy-demo) && nolabel=accepted || nolabel=refused
if [ "$action" = Deny ]; then
  grep -q require-team-label <<<"$nolabel_out" ||
    { echo "fail: Deny: a pod with no label should be refused with require-team-label, got $nolabel: $nolabel_out" >&2; exit 1; }
  norequest_out=$(probe policy-demo --labels=team=platform) && norequest=accepted || norequest=refused
  grep -q require-requests <<<"$norequest_out" ||
    { echo "fail: Deny: a pod with a label and no request should be refused with require-requests, got $norequest: $norequest_out" >&2; exit 1; }
  echo "ok: Deny refuses a pod with no label (require-team-label) and a pod with no request (require-requests)"
else
  [ "$nolabel" = accepted ] || { echo "fail: Audit: a pod with no label should be accepted, got: $nolabel_out" >&2; exit 1; }
  echo "ok: Audit accepts a pod with no label"
fi
probe policy-demo --labels=team=platform --overrides="$good" >/dev/null ||
  { echo "fail: a pod with a label and requests was refused in policy-demo" >&2; exit 1; }
echo "ok: a pod with a label and requests is accepted"
probe kube-system >/dev/null || { echo "fail: a pod with no label was refused in kube-system, which no policy governs" >&2; exit 1; }
echo "ok: a pod with no label is accepted in kube-system (not governed)"

# Cost: the key is <namespace>/<team value>. A workload with no label is under __unallocated__ (see the README).
if [ -z "$owner" ]; then key="policy-demo/__unallocated__"; else key="policy-demo/$owner"; fi
cost_key() {
  proxy opencost opencost:9003 'allocation/compute?window=10m&aggregate=namespace,label:team' 2>/dev/null |
    jq -e --arg k "$key" '.data[0] | has($k)' >/dev/null
}
poll cost_key || { echo "fail: OpenCost has no allocation named $key after 5 minutes" >&2; exit 1; }
echo "ok: OpenCost prices orphan under $key"
