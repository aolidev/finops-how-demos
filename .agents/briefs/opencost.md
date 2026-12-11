# OpenCost brief

Versions: chart `opencost` 2.5.34, appVersion 1.121.4 (Chart.yaml at tag opencost-2.5.34 confirms both). Chart README shows image tag 1.121.0 for the exporter; the UI image tag is empty, so it uses appVersion. Check the pulled image tag before you quote a version in a guide.

## Chart values (https://github.com/opencost/opencost-helm-chart/blob/opencost-2.5.34/charts/opencost/README.md)

| Key | Default |
|---|---|
| `opencost.prometheus.internal.enabled` | true |
| `opencost.prometheus.internal.namespaceName` | prometheus-system |
| `opencost.prometheus.internal.serviceName` | prometheus-server |
| `opencost.prometheus.internal.port` | 80 |
| `opencost.prometheus.internal.scheme` / `.path` | http / "" |
| `opencost.prometheus.external.enabled` / `.url` | false / https://prometheus.example.com/prometheus |
| `opencost.customPricing.enabled` | false |
| `opencost.customPricing.provider` | custom |
| `opencost.customPricing.costModel` | CPU, RAM, storage, GPU, spotCPU, spotRAM, egress keys, description |
| `opencost.exporter.defaultClusterId` | default-cluster (used when Prometheus metrics have no cluster_id) |
| `opencost.exporter.apiPort` | 9003 |
| `opencost.exporter.replicas` | 1 |
| `opencost.ui.enabled` / `opencost.ui.uiPort` | true / 9090 |

Units: CPU is per vCPU-hour, RAM per GiB-hour, storage per GiB-hour (default.json values: CPU 0.031611, RAM 0.004237, storage 0.00005479452).
Source: https://opencost.io/docs/configuration/on-prem

Snippet (https://opencost.io/docs/configuration/on-prem, same shape as the working lab file):

```yaml
opencost:
  prometheus:
    internal: {namespaceName: prometheus-system, serviceName: prometheus-server, port: 80}
  exporter: {defaultClusterId: finops-lab}
  ui: {enabled: true}
  customPricing:
    enabled: true
    costModel: {description: Lab prices, CPU: 0.136986, RAM: 0.004237, storage: 0.00005479452}
```
Install: `helm install opencost --repo https://opencost.github.io/opencost-helm-chart opencost --namespace opencost -f local.yaml`

## Ports (https://opencost.io/docs/integrations/api/)

API 9003, UI 9090. `kubectl -n opencost port-forward deployment/opencost 9003 9090`.

## Allocation API (https://opencost.io/docs/integrations/api/)

Documented endpoint: `/allocation`. Parameters:
- `window` (required): `today`, `7d`, `12h`, `lastweek`, RFC3339 pair, Unix pair.
- `aggregate`: `cluster|node|namespace|controllerKind|controller|service|pod|container|label:NAME|annotation:NAME`, comma list allowed (`namespace,label:app`).
- `step`, `resolution` (default 1m), `includeIdle` (default false, adds `__idle__`), `shareIdle` (default false, shares idle in proportion to non-idle cost, per resource), `idleByNode`.

```sh
curl -G localhost:9003/allocation -d window=7d -d aggregate=label:team -d includeIdle=true
```

Response fields (Go struct, https://raw.githubusercontent.com/opencost/opencost/v1.121.4/core/pkg/opencost/allocation.go): `name`, `properties`, `window`, `start`, `end`, `cpuCoreHours`, `cpuCoreRequestAverage`, `cpuCoreUsageAverage`, `cpuCost`, `ramCost`. `TotalCost()` and `Minutes()` are methods in v1.121.4.

## Metrics (https://opencost.io/docs/integrations/metrics)

OpenCost exports: `node_cpu_hourly_cost`, `node_ram_hourly_cost`, `node_total_hourly_cost` (labels node, instance, provider_id; USD/hour), `container_cpu_allocation` (container, node, namespace, pod; cores).
Needs from others: node-exporter (`node_cpu_seconds_total`, `node_memory_MemTotal_bytes`) and kube-state-metrics (`kube_pod_container_resource_requests`, `kube_node_status_capacity`, and more).
Scrape: interval 1m, timeout 10s, `honor_labels: true`. Example query: `sum(node_total_hourly_cost) * 730`.
Prometheus config: https://raw.githubusercontent.com/opencost/opencost/develop/kubernetes/prometheus/extraScrapeConfigs.yaml. The lab's `values-prometheus.yaml` uses job `opencost`, `dns_sd_configs` on `opencost.opencost` port 9003.

## Not verified

- `/allocation/compute` and `accumulate` for allocation: the docs page only lists `/allocation`; `accumulate` appears only for cloud-cost endpoints. Test against the running lab.
- `totalCost` and `minutes` as JSON keys of the allocation response: not confirmed in a marshal function; run curl.
- `kube_pod_labels`, `kube_namespace_labels`: not on the metrics page. They come from kube-state-metrics, and may need `--metric-labels-allowlist`.
- Service name: not scraped. The lab scrapes `opencost.opencost`, so name `opencost` in namespace `opencost`.
- https://opencost.io/docs/integrations/api/api-examples returns 404.

## Verified against the running lab (2026-12-11, OpenCost 1.121.4)

Checked by the main session on the `finops-lab` cluster, not from docs:

- `GET /allocation/compute` with `window`, `aggregate` (`namespace`, `label:team`), `includeIdle`, `shareIdle` answers. `container-cost-allocation/scripts/costs.sh` uses it.
- The JSON keys `totalCost`, `minutes`, `cpuCoreRequestAverage`, `cpuCoreUsageAverage`, `cpuCoreHours`, `cpuCost` are present on each allocation.
- `kube_pod_labels` (with `label_team`) comes from the `opencost` scrape job (`job="opencost"`), not from kube-state-metrics. kube-state-metrics in chart 30.0.0 does not export pod labels by default.
- `kube_pod_container_resource_requests` comes from both `job="opencost"` and `job="kubernetes-service-endpoints"` (kube-state-metrics). Filter on `job`.
- Service `opencost` in namespace `opencost`, ports 9003, 8081, 9090.
