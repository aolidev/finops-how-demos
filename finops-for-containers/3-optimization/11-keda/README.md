# Chapter 11: KEDA

You need chapters 03 and 07. After this chapter you can scale a workload on a number from outside the pod, and you can show that a workload at zero replicas costs nothing.

## Why

HPA (chapter 10) scales on the CPU that a pod uses. Many workers do not burn CPU while they wait: they wait for work. A queue worker with 3 pods and an empty queue uses almost no CPU, and still holds its full request. You pay for that request all month. KEDA scales on a number that does not come from the pod, for example the length of a queue. It can also take the workload to zero.

## What

KEDA has three pods: the operator, a metrics server, and an admission webhook. You write a `ScaledObject` for a Deployment. KEDA reads the trigger, and it makes and owns a HorizontalPodAutoscaler (`keda-hpa-worker`) for the step from 1 to N. KEDA itself does the step between 0 and 1.

| Release | Chart | What it does |
| :-- | :-- | :-- |
| `keda` in `keda` | `keda` 2.21.1 | The three KEDA pods, 25m request each, and the CRDs. |
| `keda-demo` in `keda-demo` | `3-optimization/11-keda/chart` (local) | `queue`, `worker`, and the `ScaledObject` for `worker`. |

| File | What it does |
| :-- | :-- |
| `11-keda.tf` | The chart version and both releases with `count = var.chapter >= 11 ? 1 : 0`. The demo waits for the `keda` release. |
| `3-optimization/11-keda/values.yaml` | The 25m requests (the chart default is 100m each). |
| `3-optimization/11-keda/chart/` | The local chart: `queue.yaml`, `worker.yaml`, `scaledobject.yaml`. |
| `3-optimization/11-keda/check.sh` | Sets the queue to 2, waits for the worker, sets the queue back to 0. |

The demo workloads have no `team` label, so the four teams of chapter 05 do not change. The three KEDA pods add 75m to the node. The pods request about 6.02 of 8 cores after this chapter.

## How

1. Install KEDA and the demo. The apply takes about 1 minute.

   ```bash
   terraform apply -var chapter=11
   ```

   You should see `Plan: 2 to add, 0 to change, 0 to destroy`.

2. Run the check. It puts 2 messages in the queue and waits for the worker. It needs about 1 minute.

   ```bash
   ./3-optimization/11-keda/check.sh
   ```

   You should see three lines that start with `ok:`.

3. Look at the worker at rest.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl -n keda-demo get scaledobject,hpa,deployment,pods
   ```

   You should see the `ScaledObject` with `READY True` and `ACTIVE False`, the HPA `keda-hpa-worker`, and `worker` at `0/0`. No pod runs.

4. Put 3 messages in the queue and watch the worker. Stop the watch with Ctrl-C.

   ```bash
   kubectl -n keda-demo scale deployment queue --replicas=3
   kubectl -n keda-demo get pods -w
   ```

   You should see 3 `worker` pods start within about 1 minute.

5. Empty the queue and watch the worker go away.

   ```bash
   kubectl -n keda-demo scale deployment queue --replicas=0
   kubectl -n keda-demo get pods -w
   ```

   You should see the 3 `worker` pods end after about 70 seconds.

## Look for

- The number that KEDA reads. This is the query of the trigger. It is the count of `queue` replicas from kube-state-metrics:

  ```bash
  kubectl get --raw '/api/v1/namespaces/prometheus-system/services/prometheus-server:80/proxy/api/v1/query?query=sum(kube_deployment_spec_replicas%7Bjob%3D%22kubernetes-service-endpoints%22%2Cnamespace%3D%22keda-demo%22%2Cdeployment%3D%22queue%22%7D)' | jq '.data.result'
  ```

- The request that you pay for. With 3 messages the namespace requests 78m (3 workers at 25m, 3 queue pods at 1m). At rest it requests nothing:

  ```bash
  kubectl get --raw '/api/v1/namespaces/prometheus-system/services/prometheus-server:80/proxy/api/v1/query?query=sum(kube_pod_container_resource_requests%7Bjob%3D%22kubernetes-service-endpoints%22%2Cnamespace%3D%22keda-demo%22%2Cresource%3D%22cpu%22%7D)' | jq '.data.result'
  ```

  At 100 USD for each vCPU for a month (chapter 04), 3 workers cost 7.50 USD a month if the queue stays full, and 0 USD with an empty queue. 3 fixed replicas cost 7.50 USD all month, also when the queue is empty.

- In OpenCost, group by namespace: `aggregate=namespace`. The namespace `keda-demo` only has a row for the minutes in which a pod ran. It is not in `label:team`, because it has no `team` label.

## Notes

- Simulated: the queue. One pod of the Deployment `queue` stands for one waiting message, and `kubectl scale` adds or removes messages. A real queue (Redis, RabbitMQ, a cloud queue) has its own trigger, and the `ScaledObject` is the same except for the `triggers` block.
- KEDA has two thresholds. `activationThreshold` (default 0) decides 0 or 1: KEDA is active while the number is above it. `threshold` decides 1 to N, through the HPA. Here the number is 2 and the threshold is 1, so the HPA asks for 2 workers.
- KEDA has two timers. `pollingInterval: 15` is how often KEDA reads the trigger at zero. `cooldownPeriod: 30` is how long the number must stay at 0 before the worker goes from 1 to 0. The default cooldown is 300 seconds. In a run of this chapter, the first worker is ready 30 to 45 seconds after the first message. Prometheus scrapes kube-state-metrics every minute, and that is most of the delay. The last worker is gone about 70 seconds after the last message.
- A trigger that sees no series ignores the value (`ignoreNullValues` is true by default), so a broken query looks like an empty queue. Read the number yourself first.
- The query filters on `job` (trap 2). Without the filter, a metric that two jobs export counts twice.
- The `cron` trigger turns a test environment off at night: `minReplicaCount: 0` and a trigger with `timezone`, `start`, `end` and `desiredReplicas`. This chapter names it and does not run it.
- KEDA 2.21 is tested on Kubernetes 1.34 to 1.36. The tutorial cluster is 1.37.0. The operator starts and the check passes. The operator restarts once at the first start, when it writes its certificates.
- Goldilocks (chapter 09) makes a VPA object for `worker` and `queue` too, in mode `Off`. The namespaces `keda` and `keda-demo` stay when you go down to chapter 10, and so do those objects until chapter 7. The removal of the releases leaves no stuck finalizer: `terraform apply -var chapter=10` takes about 8 seconds.
- If you stop `check.sh` with `kill -9`, the queue can stay full. Empty it:

  ```bash
  kubectl -n keda-demo scale deployment queue --replicas=0
  ```

## Versions

| Part | Version |
| :-- | :-- |
| `keda` chart | 2.21.1 |
| KEDA | 2.21.1 |
| `busybox` | 1.37.0 |
| `registry.k8s.io/pause` | 3.10 (multi-arch) |
| Kubernetes | 1.37.0 (KEDA tests 1.34 to 1.36) |
| `hashicorp/helm` provider | 3.3.0 |

## Sources

- Deploy: https://keda.sh/docs/2.21/deploy/
- Kubernetes support: https://keda.sh/docs/2.21/operate/cluster/
- ScaledObject spec: https://keda.sh/docs/2.21/reference/scaledobject-spec/
- Scale to zero, activation and scaling thresholds: https://keda.sh/docs/2.21/concepts/scaling-deployments/
- Prometheus trigger: https://keda.sh/docs/2.21/scalers/prometheus/
- Cron trigger: https://keda.sh/docs/2.21/scalers/cron/
- Chart values: https://github.com/kedacore/charts/tree/main/keda
