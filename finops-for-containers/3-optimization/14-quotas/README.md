# Chapter 14: Quotas

You need chapter 13. After this chapter you can cap what a team can request, and say what the cap means in USD a month.

## Why

A policy (chapter 13) says that each pod needs an owner and a request. It does not say how much. A team can still ask for 20 vCPUs, and from the moment the pod starts you pay for them. A quota is a hard cap on the requests of one namespace. The API server refuses the pod that goes over it. This happens at the door, before the pod exists, so before any cost.

A quota also gives you a number. OpenCost prices a pod on its request (chapter 04). So the CPU in the quota, times 100 USD for a vCPU a month, is the most that the team can cost for CPU. It is a ceiling.

## What

One local chart (C9) makes two objects in each of the four team namespaces.

| Object | What it does |
| :-- | :-- |
| `ResourceQuota` `team-quota` | The sum of `requests.cpu` and of `requests.memory` of all pods in the namespace cannot go over `hard`. |
| `LimitRange` `team-defaults` | A container with no request gets 50m of CPU and 64Mi of memory. |

| Team | Requests now | Quota `requests.cpu` | Quota `requests.memory` | Ceiling (CPU) |
| :-- | :-- | :-- | :-- | :-- |
| checkout | 1800m, 256Mi | 2 | 512Mi | 200 USD a month |
| search | 1400m, 256Mi | 1500m | 512Mi | 150 USD a month |
| data | 1000m, 128Mi | 1200m | 256Mi | 120 USD a month |
| platform | 600m, 128Mi | 800m | 256Mi | 80 USD a month |

| File | What it does |
| :-- | :-- |
| `14-quotas.tf` | One release, `team-quotas`, in `default`. It waits for the `teams` release, which makes the namespaces. |
| `3-optimization/14-quotas/chart/values.yaml` | One row for each team: namespace, CPU, memory. Nothing else. |
| `3-optimization/14-quotas/chart/templates/` | `quota.yaml` and `limitrange.yaml`. Each one is a `range` over the four rows. |
| `3-optimization/14-quotas/check.sh` | Reads the quotas, sends three server dry-runs, and reads the quota series in Prometheus. |

The chapter changes no pod, and adds no CPU request. The namespace `policy-demo` has no quota.

## How

1. Add the quotas. The apply takes a few seconds.

   ```bash
   terraform apply -var chapter=14
   ```

   You should see `Plan: 1 to add, 0 to change, 0 to destroy`. If you built chapter 12 with `-var fake_nodes=0`, add it here too. A variable that you leave out goes back to its default.

2. Run the check.

   ```bash
   ./3-optimization/14-quotas/check.sh
   ```

   You should see 9 lines that start with `ok:`. The last four give the ceiling of each team.

3. Read the quotas.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl get resourcequota -A
   ```

   You should see `checkout` at `requests.cpu: 1800m/2` and `platform` at `600m/800m`. The quota counts the pods that run now. It did not remove or change one of them.

4. Ask for more than the quota. `--dry-run=server` runs admission and stores nothing.

   ```bash
   kubectl -n checkout run probe --image=busybox:1.37.0 --labels=team=checkout --dry-run=server \
     --overrides='{"spec":{"containers":[{"name":"probe","image":"busybox:1.37.0","resources":{"requests":{"cpu":"500m","memory":"8Mi"}}}]}}'
   ```

   You should see `exceeded quota: team-quota, requested: requests.cpu=500m, used: requests.cpu=1800m, limited: requests.cpu=2`. Ask for `100m` and the pod is accepted.

5. See the default. A pod with a label and no resources goes to `data`.

   ```bash
   kubectl -n data run probe --image=busybox:1.37.0 --labels=team=data --dry-run=server -o jsonpath='{.spec.containers[0].resources.requests}'
   ```

   You should see `{"cpu":"50m","memory":"64Mi"}`. Without the `LimitRange` the quota system may refuse this pod, because a namespace with a quota on requests needs a request in each new pod.

6. Read the ceiling in Prometheus. Open the page with `kubectl -n prometheus-system port-forward svc/prometheus-server 9091:80`, and run this query at http://localhost:9091.

   ```text
   sum by (namespace) (kube_resourcequota{type="hard",resource="requests.cpu",job="kubernetes-service-endpoints"}) * 100
   ```

   You should see `checkout` 200, `search` 150, `data` 120 and `platform` 80. Change `hard` to `used` and you see the cost of the requests now: 180, 140, 100 and 60.

## Look for

- The refusal. The text says which quota, what you asked for, what is used, and the limit. The status is `403 Forbidden`.
- The two numbers of each team side by side: `used` is what you pay for now, `hard` is the most that you can pay for. The gap is what the team can still add.
- The `job` filter. In this cluster `kube_resourcequota` has one job, `kubernetes-service-endpoints` (kube-state-metrics). OpenCost exports other `kube_*` series, and for `kube_pod_container_resource_requests` both jobs have the series (Trap 2). Filter on `job` by habit, so a query does not count twice when a second exporter adds the series.
- The order of the doors. The `LimitRange` runs first and adds the default request. Then the policy of chapter 13 checks the label and the requests (the check passes in `Audit` and in `Deny`). The quota is last, and it counts the final request.

## Notes

- A quota on requests is a cost ceiling only for what a request prices. The ceiling in the table is for CPU. Memory adds up to 1.6 USD for `checkout` (0.5 GiB at 3.09 USD), so it is small here. A pod that uses more than it requests is priced on its usage, and the quota does not see usage.
- The quota does not change a pod that runs, and a change of quota does not either. If you set `hard` below `used`, the pods stay, and the next pod is refused.
- A quota that is too tight blocks a rolling update. The new pod and the old pod count at the same time. A Deployment with 1 replica asks for one more pod during the update (`maxSurge` 25%, rounded up). `checkout` has 1800m of 2 CPU, so a new pod of 1800m does not fit, and `kubectl rollout restart deployment/checkout -n checkout` would stall. This stall is reasoned from the Kubernetes docs, not measured. The tutorial does not run the restart, because it would change the pod that chapters 02 to 05 measure. Leave room for the surge, or set `maxSurge: 0`.
- The `LimitRange` sets `defaultRequest` only. A default limit is not needed, and a `LimitRange` does not check that a default fits the request of the pod. Use only one `LimitRange` in each namespace. With two, the default that wins is not defined. A `LimitRange` works on pods that are made after it. It does not change the pods that run.
- A quota can also count objects (`pods`, `services`) and can have scopes. This chapter uses only the two requests.
- A quota works on one namespace, so it fits one team for each namespace. A team with several namespaces needs a quota for each, or a tool above Kubernetes.
- Production does the same, and sets the quota from a budget. Chapter 15 puts the budget, the cost and this ceiling in one table.

## Versions

| Part | Version |
| :-- | :-- |
| `quotas-objects` chart | 0.1.0 (local) |
| `ResourceQuota`, `LimitRange` | `v1` |
| Kubernetes | 1.37.0 |
| `hashicorp/helm` provider | 3.3.0 |

## Sources

- Resource Quotas: https://kubernetes.io/docs/concepts/policy/resource-quotas/
- Limit Ranges: https://kubernetes.io/docs/concepts/policy/limit-range/
