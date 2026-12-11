# prometheus-community/prometheus Helm chart

Version: chart 30.0.0, appVersion Prometheus v3.16.0 (kubeVersion >=1.19). Read at git tag `prometheus-30.0.0`.
Base: https://github.com/prometheus-community/helm-charts/tree/prometheus-30.0.0/charts/prometheus
Sources: Chart.yaml, values.yaml, templates/cm.yaml, templates/_helpers.tpl (raw.githubusercontent.com, same tag).

## Subcharts (Chart.yaml dependencies, OCI ghcr.io/prometheus-community/charts)
| subchart | version | condition | default |
|---|---|---|---|
| alertmanager | 2.5.1 (appVersion v0.35.0) | alertmanager.enabled | true |
| kube-state-metrics | 9.1.0 | kube-state-metrics.enabled | true |
| prometheus-node-exporter | 6.0.0 | prometheus-node-exporter.enabled | true |
| prometheus-pushgateway | 3.11.2 | prometheus-pushgateway.enabled | true |

## BREAKING vs old chart layout
Default scrape jobs are NOT in `serverFiles.prometheus.yml` any more. They are the top-level map `scrapeConfigs` (key = job_name unless `job_name` set; `enabled: false` disables one; new keys add jobs). `serverFiles.prometheus.yml` only carries `rule_files`. Role is `endpointslice` (not `endpoints`). Do not copy pre-v25 examples.

## Default `scrapeConfigs` keys (exact job names)
prometheus, kubernetes-api-servers, kubernetes-nodes, kubernetes-nodes-cadvisor (metrics_path /metrics/cadvisor), kubernetes-service-endpoints (annotation prometheus.io/scrape=true), kubernetes-service-endpoints-slow (prometheus.io/scrape_slow, 5m), prometheus-pushgateway (service annotation prometheus.io/probe=pushgateway), kubernetes-services (blackbox probe), kubernetes-pods, kubernetes-pods-slow.
kube-state-metrics and node-exporter are scraped via kubernetes-service-endpoints (annotation based). Not verified by render: that the subcharts set that annotation.

## Disable / add a job
```yaml
scrapeConfigs:
  kubernetes-services: {enabled: false}
  my-job:
    static_configs:
      - targets: [my-svc.ns.svc:8080]
```
## extraScrapeConfigs (string, needs `|`)
```yaml
extraScrapeConfigs: |
  - job_name: 'opencost'
    static_configs:
      - targets: ['opencost.opencost.svc:9003']
```
Rendered via `tpl`, appended after scrapeConfigs.

## Alerting rules
```yaml
serverFiles:
  alerting_rules.yml:
    groups:
      - name: Instances
        rules:
          - alert: InstanceDown
            expr: up == 0
            for: 5m
            labels: {severity: page}
            annotations: {summary: 'Instance {{ $labels.instance }} down'}
```
`rule_files` default: /etc/config/recording_rules.yml, /etc/config/alerting_rules.yml (+ deprecated rules, alerts). Key `alerts` is deprecated.

## Server to Alertmanager wiring
cm.yaml adds an `alerting.alertmanagers` block when `alertmanager.enabled` or `server.alertmanagers` is set. Default (no `server.alertmanagers`): kubernetes_sd pod role, keep by release namespace, label app.kubernetes.io/instance=<release>, app.kubernetes.io/name=alertmanager (alertmanager.nameOverride), container port 9093. Override with `server.alertmanagers` (list). Optional `alertmanager.prefixURL` -> path_prefix.
Alertmanager subchart defaults override: persistence.enabled true, size 2Gi (PVC; set `alertmanager.persistence.enabled=false` on a throwaway kind lab).

## Services
- Server: `<release>-prometheus-server` (fullname helper: `<release>-<chartname>-<server.name>`; if release name contains "prometheus": `<release>-server`). server.service.servicePort 80 -> container 9090, ClusterIP. Release `prometheus` gives `prometheus-server`.
- Alertmanager: port 9093 (alertmanager chart values `service.port`), clusterPort 9094. Service name = alertmanager subchart fullname helper, expected `<release>-alertmanager`. NOT VERIFIED (alertmanager.fullname template not scraped); confirm with `kubectl get svc`.
- Pushgateway: subchart, enabled true; serviceAnnotations prometheus.io/probe: pushgateway (matches the prometheus-pushgateway job). Service name/port not verified.

## Not found
Chart README at tag not scraped; values.yaml and templates used instead.

## Verified against the running lab (2026-12-11, chart 30.0.0)

Checked by the main session on `finops-lab`, not from docs: kube-state-metrics and node-exporter are scraped by `job="kubernetes-service-endpoints"` (5 targets up); `kubernetes-nodes-cadvisor` is up; service `prometheus-server` port 80 in `prometheus-system`.
