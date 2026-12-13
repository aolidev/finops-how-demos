# Chapter 12: Nodes

You need chapters 03 and 04. After this chapter you can add a node that costs money and does no work, read what it adds to the idle cost, and remove it.

## Why

Chapters 04 to 06 showed idle cost: capacity that nobody requested. So far the idle part was small, because the cluster has one node. A real cluster has many nodes, and the node is the unit that you pay for. You pay for it when it is empty, and you pay the same when it is full. Pods decide how many nodes you need. This chapter adds a node by hand, so you see the cost move, and see it move back.

## What

A real second node needs a second kind container and more CPUs than a laptop has. KWOK (Kubernetes WithOut Kubelet) gives you a cheaper way. It plays the kubelet of nodes that do not exist: the node is an object in the API, and KWOK keeps it `Ready`. The scheduler, kube-state-metrics and OpenCost see a real node of 4 vCPUs and 16Gi.

| Release | What it does |
| :-- | :-- |
| `kwok` | The KWOK controller in `kube-system`. It manages only nodes with the annotation `kwok.x-k8s.io/node: fake`. |
| `kwok-stage-fast` | The rules for what a fake node and a fake pod do (turn `Ready`, turn `Running`). Without them nothing changes state. |
| `fake-nodes` | A local chart. It makes one `Node` for each unit of `fake_nodes`. |

| File | What it does |
| :-- | :-- |
| `12-nodes.tf` | The three releases, the chart versions, and the variable `fake_nodes` (0 to 3, default 1). |
| `3-optimization/12-nodes/values.yaml` | `hostNetwork: true`, which the chart asks for on kind, and a request of 50m CPU. |
| `3-optimization/12-nodes/chart/` | The `Node` template: label `type=kwok`, taint `kwok.x-k8s.io/node=fake:NoSchedule`, 4 vCPUs, 16Gi. |
| `3-optimization/12-nodes/check.sh` | Exits 0 when the fake node is `Ready`, has 4 CPUs, runs no team pod, and OpenCost prices it. |

The KWOK controller adds 50m to the requests. The fake node adds none: it has no real CPU use.

## How

1. Add the node. The apply takes about 1 minute.

   ```bash
   terraform apply -var chapter=12
   ```

   You should see `Plan: 3 to add, 0 to change, 0 to destroy`.

2. Run the check. It waits up to 5 minutes.

   ```bash
   ./3-optimization/12-nodes/check.sh
   ```

   You should see a line that starts with `ok: kwok-node-0 is Ready with 4 allocatable CPUs`.

3. Read the nodes.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl get nodes
   ```

   You should see two nodes: the control plane, and `kwok-node-0` with the version `fake`.

4. Wait 5 minutes. In a second terminal, open a path to OpenCost: `kubectl port-forward -n opencost service/opencost 9003`. Then read the idle cost of the cluster (cost per month).

   ```bash
   curl -s 'localhost:9003/allocation/compute?window=3m&aggregate=cluster&includeIdle=true' |
     jq '.data[0].__idle__ | .totalCost / .minutes * 60 * 730 | round'
   ```

   You should see about `676`. Without the node it is about `235`.

5. Remove the node and read the same number 5 minutes later.

   ```bash
   terraform apply -var chapter=12 -var fake_nodes=0
   ```

   You should see `kubectl get nodes` list one node, and the idle cost go back to about `235`.

## Look for

- The node price. Prometheus holds one price for each node. Both nodes have the same CPU price, so the fake node costs 4 x 0.136986 USD an hour for CPU. Its 16Gi of memory costs more on top. That is about 449 USD a month.

  ```promql
  node_total_hourly_cost{job="opencost"}
  node_cpu_hourly_cost{job="opencost"}
  ```

- The idle share of chapter 06. The rule counts all the CPU that the nodes can allocate, so the fake node moves it. The share was 26% with one node. It is 50% with two, and `IdleCpuShareHigh` stays active.

  ```promql
  1 - (sum(kube_pod_container_resource_requests{resource="cpu", job="kubernetes-service-endpoints"})
  / sum(kube_node_status_allocatable{resource="cpu", job="kubernetes-service-endpoints"}))
  ```

- The empty node. Only three pods run on it, and they belong to DaemonSets: `kindnet`, `kube-proxy` and `node-exporter`. A DaemonSet runs on every node and tolerates every taint, so it ignores the KWOK taint.

  ```bash
  kubectl get pods -A -o wide --field-selector spec.nodeName=kwok-node-0
  ```

- The taint. A team pod does not land on the fake node, because it has no toleration. Without the taint, the scheduler puts real work on a node that has no kubelet.

## Notes

- This chapter measured the idle cost with OpenCost 1.121.4, 3 minutes after the data settles. It is 235 USD a month with the control plane only, and 676 with one fake node. The difference, 441 USD, is the node: 4 vCPUs x 100 USD, plus its memory. OpenCost prices a fake node like a real one, because it reads the node from kube-state-metrics.
- OpenCost needs about 3 to 5 minutes after the node appears before the cost shows in the allocation API. The metric `node_cpu_hourly_cost` is there after one scrape.
- Requests decide how many nodes you need. 5.87 vCPUs of requests fill 73% of a node of 8. Add more than 2.1 vCPUs of requests and the node is full: the next pod stays `Pending`, and it needs a second node. In production, an autoscaler such as Cluster Autoscaler or Karpenter does by rule what you did by hand. It adds a node for pods that do not fit, and removes a node that nobody needs.
- The fake node has a known limit: it has no kubelet. It has no cAdvisor data, so `container_*` series do not exist for it. Check 01 wants exactly one node, so it fails while a fake node exists. Check 03 reads the cAdvisor target of the first node. It passed in the test run, and it can fail if the fake node comes first. Run `terraform apply -var chapter=12 -var fake_nodes=0` before you run an earlier check.
- A query for real nodes filters on `type!=kwok`.
- `fake_nodes` accepts 0 to 3. `terraform plan -var fake_nodes=4` stops with an error. (`terraform validate` does not read variable values.)
- Simulated: the node. It has no kubelet, no disk and no real CPU. The price and the idle cost are real sums on a fake node. No autoscaler runs in this chapter.
- The chart says to set `hostNetwork: true` on a kind cluster, so `3-optimization/12-nodes/values.yaml` sets it.

## Versions

| Part | Version |
| :-- | :-- |
| `kwok` chart | 0.3.0 |
| `stage-fast` chart | 0.3.0 |
| KWOK | v0.8.0 |
| `hashicorp/helm` provider | 3.3.0 |

## Sources

- KWOK in a cluster: https://kwok.sigs.k8s.io/docs/user/kwok-in-cluster/
- Manage nodes and pods: https://kwok.sigs.k8s.io/docs/user/kwok-manage-nodes-and-pods/
- Charts: https://github.com/kubernetes-sigs/kwok/tree/main/charts
- OpenCost metrics: https://opencost.io/docs/integrations/metrics
- OpenCost API: https://opencost.io/docs/integrations/api/
