# Chapter 13: Policy

You need chapter 12. After this chapter you can refuse a pod that has no owner or no request. You can also say why you turn the rule on in three steps.

## Why

Chapters 01 to 12 show cost and lower it. A pod with no `team` label has no owner: its cost goes to `__unallocated__` and nobody pays it. A pod with no request is priced on what it uses, and the scheduler counts nothing for it. Both leaks start at the door. A policy closes the door. Kyverno runs the rule on every pod request, before the pod exists.

## What

Kyverno is an admission webhook. The API server asks it about each pod that is made or changed, and Kyverno answers yes or no. A `ValidatingPolicy` holds the rule in CEL, the language of Kubernetes validation rules. The field `validationActions` says what happens when the rule fails: `Audit` lets the pod in and writes a report, `Deny` refuses the pod.

| Release | Chart | What it does |
| :-- | :-- | :-- |
| `kyverno` in `kyverno` | `kyverno` 3.10.0 | The admission controller and the reports controller. The background and cleanup controllers are off. |
| `policy-objects` in `policy-demo` | `3-optimization/13-policy/chart` (local) | The two policies, and the Deployment `orphan`. |

| Policy | The rule |
| :-- | :-- |
| `require-team-label` | Every pod has a label `team` that is not empty. |
| `require-requests` | Every container and init container has a CPU request and a memory request. |

| File | What it does |
| :-- | :-- |
| `13-policy.tf` | The two releases, and the variables `policy_action` (`Audit` or `Deny`) and `orphan_team`. |
| `3-optimization/13-policy/values.yaml` | 25m of CPU for the admission controller and for the reports controller. The chart default is 100m for each. |
| `3-optimization/13-policy/chart/templates/` | `policies.yaml` (the two policies) and `orphan.yaml`. |
| `3-optimization/13-policy/check.sh` | Reads the action and the owner from the cluster, and checks what must be true for that pair. |

The policies match pods in `checkout`, `search`, `data`, `platform` and `policy-demo` only. The services of chapters 01 to 12 have no `team` label. A rule on the whole cluster in mode `Deny` would stop the next Prometheus pod. `orphan` is a Deployment in `policy-demo`. With `orphan_team` empty it has no label and no request, and it is busy for 1 second in 40. At rest the chapter adds 50m of CPU requests to the node.

## How

1. Install Kyverno and the two policies in mode `Audit`. The apply takes about 1 minute. If you built chapter 12 with `-var fake_nodes=0`, add it here too. A variable that you leave out goes back to its default.

   ```bash
   terraform apply -var chapter=13
   ```

   You should see `Plan: 2 to add, 0 to change, 0 to destroy`.

2. Run the check.

   ```bash
   ./3-optimization/13-policy/check.sh
   ```

   You should see 8 lines that start with `ok:`. The third one says `action Audit, orphan owner 'none'`.

3. Read the report. Kyverno writes one PolicyReport for each workload and each pod.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl -n policy-demo get policyreports -o wide
   ```

   You should see `orphan` twice (Deployment and Pod) with `FAIL` at 2. A report appears within about 30 seconds.

4. See what `orphan` costs. It has no label, so OpenCost puts it under `__unallocated__`. Wait about 3 minutes after the apply.

   ```bash
   kubectl get --raw '/api/v1/namespaces/opencost/services/opencost:9003/proxy/allocation/compute?window=10m&aggregate=namespace,label:team' | jq '.data[0] | with_entries(select(.key | startswith("policy-demo"))) | map_values({cost: .totalCost, cpuRequest: .cpuCoreRequestAverage, cpuUsage: .cpuCoreUsageAverage})'
   ```

   You should see the key `policy-demo/__unallocated__` with a request of 0 and a usage of about 0.026 cores. Mode `Audit` lets the pod run, so the leak is open.

5. Fix `orphan`. Give it an owner and a request, and keep mode `Audit`.

   ```bash
   terraform apply -var chapter=13 -var orphan_team=platform
   ```

   You should see `Plan: 0 to add, 1 to change, 0 to destroy`. Run the check again. Both reports have `PASS` at 2 after about 10 seconds, and in OpenCost the key is `policy-demo/platform`.

6. Turn on `Deny`.

   ```bash
   terraform apply -var chapter=13 -var orphan_team=platform -var policy_action=Deny
   kubectl -n policy-demo run probe --image=busybox:1.37.0 --dry-run=server
   ```

   You should see `denied the request: Policy require-requests failed` and `Policy require-team-label failed`. The check passes in both modes.

7. Look at the door from the other side. A pod with an owner and a request goes in. A pod with a label and no request does not.

   ```bash
   kubectl -n policy-demo run probe --image=busybox:1.37.0 --labels=team=platform --dry-run=server
   ```

   You should see `denied the request: Policy require-requests failed`. Add a request and the same pod is accepted (the check does this).

## Look for

- The refusal, in the words of the policy. The `message` of each rule is the text that the person who runs `kubectl` reads, so it names the policy and says what to fix.
- `orphan` under `__unallocated__` before the fix, and under `platform` after it. The key of `aggregate=namespace,label:team` is `<namespace>/<team>`. A namespace has no `team` label here, so the label comes from the pod only.
- The cost of a pod with no request. `orphan` has `cpuCoreRequestAverage` 0, and OpenCost prices its CPU on usage, about 0.026 cores or 2.6 USD a month. With a request of 25m the price is the larger of request and usage (here usage, 0.028 cores). The owner changes, and the price changes little. The request matters for the scheduler and for the quota of chapter 14.
- What Deny does not do. It does not stop a pod that runs: after step 6 the pod of `orphan` is still there. It stops the next pod. A Deployment with no request is refused when you make it, before its pod exists.

## Notes

- Simulated: the offender. `orphan` stands for a workload that a team forgot to label. It is real work for the API server and OpenCost, and it is the only pod that breaks the rules.
- Audit, fix, Deny is the order for production too. Audit shows what would break. You fix the owners. Then Deny refuses only new offenders. If you turn on Deny first, it stops a rollout. Try it: `terraform apply -var chapter=13 -var policy_action=Deny` with `orphan_team` empty fails, because the API server refuses the change to the Deployment `orphan`. The failed apply leaves the release in a failed state, and the next apply can print `inconsistent result` once. Run it again and the plan says `No changes`.
- Going back from `-var policy_action=Deny` to the defaults (`Audit`, `orphan_team` empty) fails with `Error upgrading chart`. The `Deny` policy refuses the unlabeled `orphan` before the policy changes to `Audit`. Keep `-var orphan_team=platform` on that apply. Or apply `Audit` with the owner first, then remove the owner. A plain re-run of the same apply also passed once, because the order of the two changes is a race.
- `failurePolicy: Ignore` is set on each policy. If the Kyverno pod is down, the API server lets the pod in and the rule does not run. The default is `Fail`, which refuses every pod in the governed namespaces while Kyverno is down. The laptop uses `Ignore`. Production uses `Fail` and three replicas of the admission controller. The webhooks that Kyverno keeps at `Fail` (for the policy objects, for exceptions) only cover Kyverno's own kinds.
- The rule for namespaces is a list in `3-optimization/13-policy/chart/values.yaml`. What is left in `__unallocated__` after this chapter is the platform: kube-system, Prometheus, OpenCost, Grafana and the other services. Check with `aggregate=namespace`. Production matches all namespaces, gives the platform an owner label, and records each exemption in a `PolicyException`.
- `ValidatingPolicy` has `autogen`: a rule on pods is also written for Deployments, StatefulSets, DaemonSets, Jobs and CronJobs, and the CEL is rewritten to `object.spec.template.spec`. `kubectl get validatingpolicy require-requests -o yaml` shows it in `status.autogen`.
- A server dry-run (`--dry-run=server`) runs admission and stores nothing, so the check sends probes without a pod to clean up.
- The report of a pod that was made while Kyverno was down comes from the background scan of the reports controller. In a run of this chapter it took about 40 seconds. The check waits up to 5 minutes.
- Resources: the two pods ask for 50m of CPU and 192Mi of memory. In a run they used 6m of CPU and about 125Mi. The chart also has a pre-delete hook (`kyverno-rm-webhooks`) that removes the webhooks when the release goes. After `terraform apply -var chapter=12`, no Kyverno webhook is left, and a pod starts. The release leaves 5 CRDs of the legacy group `kyverno.io` (the chart marks them to keep) and the empty namespaces `kyverno` and `policy-demo`. Applying chapter 13 again works.
- Kyverno 1.20 supports Kubernetes 1.34 to 1.37. The tutorial cluster is 1.37.0. The legacy `ClusterPolicy` kind is deprecated in 1.20, so this chapter uses `ValidatingPolicy`.

## Versions

| Part | Version |
| :-- | :-- |
| `kyverno` chart | 3.10.0 |
| Kyverno | v1.20.0 |
| `ValidatingPolicy` | `policies.kyverno.io/v1` |
| PolicyReport | `wgpolicyk8s.io/v1alpha2` |
| `busybox` | 1.37.0 |
| Kubernetes | 1.37.0 |
| `hashicorp/helm` provider | 3.3.0 |

## Sources

- Install: https://kyverno.io/docs/installation/methods/
- Releases and supported Kubernetes versions: https://kyverno.io/docs/installation/releases/
- Customization (failure policy, webhooks): https://kyverno.io/docs/installation/customization/
- ValidatingPolicy: https://kyverno.io/docs/policy-types/validating-policy/
- Policy reports: https://kyverno.io/docs/guides/reports/
- Chart values: https://github.com/kyverno/kyverno/tree/release-1.20/charts/kyverno
- OpenCost allocation API: https://opencost.io/docs/integrations/api/
