# Chapter 10: HPA

You need chapter 07. After this chapter you can scale a workload on CPU, and you can say why a wrong request gives a wrong scale.

## Why

A fixed number of replicas is a bet. Too few, and users wait. Too many, and you pay for requests that nobody uses. A HorizontalPodAutoscaler (HPA) changes the number of replicas from the load that it sees. You pay for replicas times request, so the HPA turns load into money, up and down.

## What

The HPA reads CPU usage from the metrics API of chapter 07. It does not read Prometheus. It compares the average usage of the pods with their request:

```text
utilization = usage / request
desired replicas = ceil( current replicas * current utilization / target utilization )
```

With a request of 50m and a target of 50%, the HPA wants 25m of usage for each pod. If one pod uses 94m, utilization is 188%, and desired replicas is ceil(1 * 188 / 50) = 4. A pod with no CPU request has no utilization, and the HPA does nothing.

| Release | Chart | What it does |
| :-- | :-- | :-- |
| `hpa-demo` in `hpa-demo` | `3-optimization/10-hpa/chart` (local) | `web`, `load`, a Service for `web`, and the HPA for `web`. |

| File | What it does |
| :-- | :-- |
| `10-hpa.tf` | The release with `count = var.chapter >= 10 ? 1 : 0`. It waits for `metrics-server`. |
| `3-optimization/10-hpa/chart/values.yaml` | Request 50m, limit 100m, target 50%, 1 to 4 replicas, scale-down window 60 seconds. |
| `3-optimization/10-hpa/chart/templates/` | `web.yaml` (httpd with a CGI script that counts in a loop), `load.yaml` (a `wget` loop), `hpa.yaml`. |
| `3-optimization/10-hpa/check.sh` | Starts the load, waits for 2 or more replicas, stops the load. |

`web` does CPU work for each request. `load` has 0 replicas at rest. The pods have no `team` label, so the four teams of chapter 05 do not change. At rest the chapter adds 50m to the node. The pods request about 6.12 of 8 cores after this chapter.

## How

1. Install the demo. The apply takes about 1 minute.

   ```bash
   terraform apply -var chapter=10
   ```

   You should see `Plan: 1 to add, 0 to change, 0 to destroy`.

2. Run the check. It starts the load, waits for the second replica, and stops the load. It needs about 1 minute.

   ```bash
   ./3-optimization/10-hpa/check.sh
   ```

   You should see three lines that start with `ok:`.

3. Look at `web` at rest.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl -n hpa-demo get hpa,deployment
   ```

   You should see `TARGETS` near `2%/50%` and `web` at 1 replica. `load` is at `0/0`.

4. Start the load and watch the HPA. Stop the watch with Ctrl-C.

   ```bash
   kubectl -n hpa-demo scale deployment load --replicas=1
   kubectl -n hpa-demo get hpa web --watch
   ```

   You should see `TARGETS` above 100% and `REPLICAS` go from 1 to 4 within about 1 minute.

5. Stop the load and watch `web` go down.

   ```bash
   kubectl -n hpa-demo scale deployment load --replicas=0
   kubectl -n hpa-demo get hpa web --watch
   ```

   You should see `TARGETS` fall to about 2%, and `REPLICAS` go from 4 to 1 about 2 minutes after the load stopped.

## Look for

- The usage that the HPA reads:

  ```bash
  kubectl top pods -n hpa-demo
  ```

- The request that you pay for. At rest the namespace requests 0.05 CPU. With 4 replicas it requests 0.2 CPU:

  ```bash
  kubectl get --raw '/api/v1/namespaces/prometheus-system/services/prometheus-server:80/proxy/api/v1/query?query=sum(kube_pod_container_resource_requests%7Bjob%3D%22kubernetes-service-endpoints%22%2Cnamespace%3D%22hpa-demo%22%2Cresource%3D%22cpu%22%7D)' | jq '.data.result'
  ```

  At 100 USD for each vCPU for a month (chapter 04), 1 replica costs 5 USD a month and 4 replicas cost 20 USD a month. You pay the 20 USD only while the load lasts.

- A wrong request gives a wrong scale. The pod that uses 94m is at 188% of a 50m request and at 47% of a 200m request. With the 200m request the HPA does not scale, and you reserve 4 times more CPU for the same work.

- In OpenCost, group by namespace: `aggregate=namespace`. The namespace `hpa-demo` is not in `label:team`, because it has no `team` label.

## Notes

- Simulated: the load. The Deployment `load` calls `web` in a loop, and `kubectl scale` turns it on and off. `web` burns CPU with a shell loop in a CGI script, so every request costs CPU.
- The image `registry.k8s.io/hpa-example` of the Kubernetes walkthrough is `amd64` only. It fails on Apple silicon with `exec format error`, so this chapter uses `busybox:1.37.0` (multi-arch).
- The limit is 100m, twice the request. A pod cannot use more than its limit, so utilization stops near 200% and the HPA goes up in steps. This is also why 1 `load` pod keeps 4 replicas at about 64%: the maximum is 4.
- The default scale-down window is 300 seconds. Here it is 60 seconds (`behavior.scaleDown.stabilizationWindowSeconds`), so you do not wait 5 minutes. The HPA takes the highest recommendation of the window, so it never removes a replica at the first quiet moment.
- The HPA ignores a change of less than 10% (the tolerance). metrics-server refreshes usage every 15 seconds, and the HPA reads it every 15 seconds.
- `web` has no `replicas` field. With that field, each `terraform apply` resets the count to its value.
- Goldilocks (chapter 09) makes a VPA object for `web` too, in mode `Off`. Do not set a VPA to a mode that changes pods on the same CPU metric as an HPA: both fight over the same signal.
- If you stop `check.sh` with `kill -9`, the load can stay on. Turn it off:

  ```bash
  kubectl -n hpa-demo scale deployment load --replicas=0
  ```

## Versions

| Part | Version |
| :-- | :-- |
| HPA API | `autoscaling/v2` (Kubernetes 1.37.0) |
| `busybox` | 1.37.0 |
| `hashicorp/helm` provider | 3.3.0 |

## Sources

- HPA concept and algorithm: https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/
- HPA walkthrough: https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale-walkthrough/
- Image architecture issue: https://github.com/kubernetes/website/issues/52532
