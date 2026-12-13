# Chapter 03: Prometheus

You need chapter 01 (chapter 02 is not required). After this chapter you can compare what each namespace requested with what it used.

## Why

A cost has two inputs: what a team **requested** and what the team **used**. Kubernetes shows both only for this moment. It forgets the past. A cost report needs history, so something must record both numbers over time. Prometheus does this. It reads numbers from the cluster every minute and stores them.

## What

A metric is a **time series**: a name, some labels, and a list of (time, value) pairs. For example, `kube_pod_container_resource_requests{namespace="kube-system", resource="cpu"}` is one series for each container.

Two sources feed the two numbers that we compare:

| Number | Source | Metric |
| :-- | :-- | :-- |
| Requests | kube-state-metrics: it reads the Kubernetes API | `kube_pod_container_resource_requests` |
| Usage | cAdvisor: it runs inside the kubelet on each node | `container_cpu_usage_seconds_total` |

Prometheus calls each source a **job**. This chapter adds one Helm release, `prometheus`, in the namespace `prometheus-system`. The chart installs the server, kube-state-metrics and node-exporter. Pushgateway and Alertmanager are off.

| File | What it does |
| :-- | :-- |
| `03-prometheus.tf` | The chart version, the release, and the line that loads the values files. |
| `1-kubernetes/03-prometheus/prometheus-values.yaml` | Settings for this chapter: Pushgateway and Alertmanager off. |
| `1-kubernetes/03-prometheus/check.sh` | Exits 0 when Prometheus answers and has both numbers. |

## How

1. Install Prometheus. The apply takes about 2 minutes.

   ```bash
   terraform apply -var chapter=3
   ```

   You should see `Resources: 1 added`.

2. Run the check. It waits up to 5 minutes for the first metrics.

   ```bash
   ./1-kubernetes/03-prometheus/check.sh
   ```

   You should see a line that starts with `ok: cadvisor up`.

3. Open a path to Prometheus. Run this in a second terminal and leave it open. Port 9091 is the port of Prometheus in this tutorial.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl port-forward -n prometheus-system svc/prometheus-server 9091:80
   ```

   You should see `Forwarding from 127.0.0.1:9091`.

4. Ask for the CPU that each namespace requested, in cores.

   ```bash
   curl -s localhost:9091/api/v1/query --data-urlencode \
     'query=sum by (namespace) (kube_pod_container_resource_requests{job="kubernetes-service-endpoints", resource="cpu"})' |
     jq -c '.data.result[] | [.metric.namespace, .value[1]]'
   ```

   You should see `["kube-system","0.95..."]`. Namespaces with no request do not appear.

5. Ask for the CPU that each namespace used. Wait 2 minutes after step 1: `rate` needs two samples.

   ```bash
   curl -s localhost:9091/api/v1/query --data-urlencode \
     'query=sum by (namespace) (rate(container_cpu_usage_seconds_total{job="kubernetes-nodes-cadvisor", container!=""}[5m]))' |
     jq -c '.data.result[] | [.metric.namespace, .value[1]]'
   ```

   You should see `kube-system` with a number far below 0.95, and also `prometheus-system`.

## Look for

Compare the two answers. `kube-system` requested about 0.95 cores and used about 0.03. The difference is waste: capacity that is reserved but not used. You pay for it.

`prometheus-system` used CPU, but it requested nothing, so it has no row in step 4. A pod with no request is a risk: the scheduler does not count it. Chapter 02 gives each team a request on purpose.

Divide the two queries to see one number for each namespace. It is the share of the request that the namespace uses.

```text
sum by (namespace) (rate(container_cpu_usage_seconds_total{job="kubernetes-nodes-cadvisor", container!=""}[5m]))
/
sum by (namespace) (kube_pod_container_resource_requests{job="kubernetes-service-endpoints", resource="cpu"})
```

Open http://localhost:9091/targets in a browser. You should see the jobs `kubernetes-nodes-cadvisor` and `kubernetes-service-endpoints`, all with state `UP`. Look at the pods:

```bash
kubectl get pods -n prometheus-system
```

You should see `prometheus-server`, `prometheus-kube-state-metrics` and `prometheus-prometheus-node-exporter`, all `Running`.

## Notes

- Always filter on `job`. From chapter 04, OpenCost exports `kube_pod_container_resource_requests` too, with `job="opencost"`. A query with no `job` filter counts each request twice. `kubernetes-service-endpoints` is the kube-state-metrics job, so the query stays correct.
- The filter `container!=""` is necessary. cAdvisor also reports one series for the whole pod, with an empty `container` label. Without the filter, usage counts twice.
- Requests are a gauge. Usage is a counter. `container_cpu_usage_seconds_total` only grows, so you take `rate()` to get cores. The unit is CPU seconds per second.
- The check uses `kube-system`. It does not need a team workload, so it passes at chapter 03 on an empty cluster.
- `03-prometheus.tf` has one `for` expression. It finds every file `<section>/NN-slug/prometheus-values.yaml` and keeps those whose number is at most `var.chapter`. `fileset` lists the files. `dirname` and `basename` give the chapter folder. `substr` and `parseint` read its two digits. Chapter 04 adds a scrape job, and chapter 06 turns Alertmanager on. They each add a file in their own folder, so no chapter edits this one. A later file wins.
- `terraform apply -var chapter=2` removes Prometheus and the data that it stored.
- In production, many teams install `kube-prometheus-stack`: it installs Prometheus, Grafana, Alertmanager and an operator in one chart. This tutorial installs one service for each chapter, so it uses the plain `prometheus` chart.

## Versions

| Part | Version |
| :-- | :-- |
| `prometheus-community/prometheus` chart | 30.0.0 |
| Prometheus | v3.16.0 |
| kube-state-metrics subchart | 9.1.0 |
| prometheus-node-exporter subchart | 6.0.0 |
| Terraform functions `fileset`, `parseint` | in Terraform 1.6 and newer, the floor of this tutorial |

## Sources

- Prometheus chart 30.0.0: https://github.com/prometheus-community/helm-charts/tree/prometheus-30.0.0/charts/prometheus
- PromQL basics: https://prometheus.io/docs/prometheus/latest/querying/basics/
- kube-state-metrics pod metrics: https://github.com/kubernetes/kube-state-metrics/blob/main/docs/metrics/workload/pod-metrics.md
- API server proxy to a service: https://kubernetes.io/docs/tasks/access-application-cluster/access-cluster-services/
- `fileset`: https://developer.hashicorp.com/terraform/language/v1.6.x/functions/fileset
- `parseint`: https://developer.hashicorp.com/terraform/language/v1.6.x/functions/parseint
