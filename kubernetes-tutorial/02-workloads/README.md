# Chapter 02: workloads

You need the cluster of chapter 01. After this chapter you can read what each pod reserves and who owns it, with `kubectl` only.

## Why

A node costs the same whether pods use it or not. So the first question about cost is not "what does a pod use?" but "what does a pod **request**?". A **request** is the CPU and memory that a pod asks the scheduler to reserve. The second question is "who owns the pod?". Kubernetes does not know teams. You must write the owner on the pod as a **label**, a key and value pair such as `team=checkout`.

## What

This chapter adds one resource: the Helm release `teams`. It runs four teams of the lab, each in its own namespace. Each team runs one pod that burns about half of the CPU it requests.

| Team | Namespace | CPU request | Memory request |
| :-- | :-- | :-- | :-- |
| checkout | `checkout` | 1800m | 256Mi |
| search | `search` | 1400m | 256Mi |
| data | `data` | 1000m | 128Mi |
| platform | `platform` | 600m | 128Mi |

The sum is 4800m, which is 4.8 of the 8 CPUs of the node. `1000m` (one thousand millicores) is one CPU.

| File | What it does |
| :-- | :-- |
| `02-workloads.tf` | One `helm_release` of the chart `container-cost-allocation/charts/teams`. It has `count = var.chapter >= 2 ? 1 : 0`. |
| `02-workloads/check.sh` | Exits 0 when the four Deployments are available, each pod has a `team` label, and the CPU requests sum to 4800m. |

The chart is the one of the lab. The tutorial reads it and never changes it.

## How

1. Add the workloads. The apply takes about 1 minute.

   ```bash
   terraform apply -var chapter=2
   ```

   You should see `Resources: 1 added`.

2. Run the check.

   ```bash
   ./02-workloads/check.sh
   ```

   You should see `ok: 4 teams available, each pod has a team label, CPU requests 4800m`.

3. Point kubectl at the cluster.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   ```

4. List the pods with their labels.

   ```bash
   kubectl get pods -A -L team,cost-center
   ```

   You should see four pods in the namespaces `checkout`, `search`, `data` and `platform`. The columns `TEAM` and `COST-CENTER` show the labels. The pods of `kube-system` have empty values.

5. See what the node reserved.

   ```bash
   kubectl describe node | grep -A 12 "Allocated resources"
   ```

   You should see `cpu` requests of `5750m (71%)`. That is the 4800m of the teams plus 950m of `kube-system`. The limits are `4800m`: the team pods set a limit equal to the request, and the pods of `kube-system` set none.

## Look for

In the output of step 5, find the line `cpu` under "Allocated resources". The Requests column is the sum of all requests on the node. Compare it with the 8 CPUs of chapter 01. What is left, about 2250m, is the CPU that no pod has reserved.

Look at one pod in detail.

```bash
kubectl -n search get pod -l app=search -o jsonpath='{.items[0].status.qosClass}{"\n"}'
```

You should see `Guaranteed`. The request and the limit of the pod are equal, and that is the rule for this **QoS class** (quality of service class). Kubernetes removes `Guaranteed` pods last when a node runs out of memory.

Read the labels from the Deployment, then from the pod.

```bash
kubectl -n checkout get deployment checkout -o jsonpath='{.metadata.labels}{"\n"}'
kubectl -n checkout get pod -l app=checkout -o jsonpath='{.items[0].metadata.labels}{"\n"}'
```

You should see the labels `team`, `app`, `env` and `cost-center` in both outputs.

## Notes

- A request is a reservation, not a measure of use. The scheduler never places a pod on a node that has no room for its requests, even if the node is idle. This is why cost tools charge for the request.
- Chapter 04 shows the rule: cost is price times the greater of the request and the usage. These pods use about half of what they request, so the other half is waste that the team pays for.
- Here the request equals the limit, and so the QoS class is `Guaranteed`. A pod with a lower request than its limit is `Burstable`. A pod with neither is `BestEffort`. Production often uses `Burstable` to pack more pods on a node.
- Cost tools group by the labels on the **pod**, which is `spec.template.metadata.labels` in a Deployment. A label on the Deployment (`metadata.labels`) or on the namespace does not reach the pod. Here all three carry `team`, but only the pod label counts.
- A pod that has no `team` label has no owner. Cost tools put its cost in a bucket named `__unallocated__`. In production, a policy engine can refuse pods with no label. Milestone 3 of this series covers that.
- The key `cost-center` is a second grouping that finance often needs. All four teams share `cc-1200` here.
- The release lives in the namespace `default`, but the chart creates the four team namespaces itself. A `terraform apply -var chapter=1` removes them again.

## Versions

| Part | Version |
| :-- | :-- |
| Chart `teams` | local, `container-cost-allocation/charts/teams` |
| `hashicorp/helm` provider | 3.3.0 |
| Pod image | `busybox:1.37.0` |

## Sources

- Requests and limits: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
- Labels: https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/
- QoS classes: https://kubernetes.io/docs/concepts/workloads/pods/pod-qos/
- `helm_release` resource: https://registry.terraform.io/providers/hashicorp/helm/3.3.0/docs/resources/release
