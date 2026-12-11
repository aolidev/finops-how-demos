# Alertmanager (bundled by prometheus chart 30.0.0)

Version: Alertmanager v0.35.0 = appVersion of alertmanager subchart 2.5.1, the version pinned by prometheus chart 30.0.0.
Sources: https://raw.githubusercontent.com/prometheus-community/helm-charts/prometheus-30.0.0/charts/prometheus/Chart.yaml ; https://raw.githubusercontent.com/prometheus-community/helm-charts/alertmanager-2.5.1/charts/alertmanager/{Chart,values}.yaml ; https://raw.githubusercontent.com/prometheus/alertmanager/v0.35.0/api/v2/openapi.yaml ; https://prometheus.io/docs/alerting/latest/configuration/ (latest docs, not pinned).

## Chart values (alertmanager subchart, set under `alertmanager:` in prometheus chart)
Default `config`: receivers [default-receiver (no integrations)], route {group_wait 10s, group_interval 5m, receiver default-receiver, repeat_interval 3h}, templates '/etc/alertmanager/*.tmpl'. `service.port` 9093. Pod args/health: /-/healthy, /-/ready.

## Null receiver config (chart values)
```yaml
alertmanager:
  config:
    route:
      receiver: "null"
      group_wait: 10s
      group_interval: 5m
      repeat_interval: 3h
    receivers:
      - name: "null"
```
A receiver with only `name` is how the chart's own default is written (default-receiver, integrations commented out). Docs scraped show all integration lists optional but state no "null receiver" idiom; the quoted "null" avoids YAML null.

## API v2 (basePath /api/v2/)
- GET /api/v2/alerts. Query: active, silenced, inhibited, unprocessed (bool, default true), filter (repeatable matcher e.g. alertname="X"), receiver (regex). Returns array.
- Also: /api/v2/alerts/groups, /api/v2/status, /api/v2/receivers, /api/v2/silences. POST /api/v2/alerts creates alerts (useful to inject a test alert).
```sh
curl -s http://<alertmanager-svc>:9093/api/v2/alerts
curl -s 'http://<alertmanager-svc>:9093/api/v2/alerts?active=true&silenced=false&inhibited=false'
```
## Alert states
Field `status.state` enum: `unprocessed`, `active`, `suppressed`. Also `status.silencedBy[]`, `status.inhibitedBy[]`. (Prometheus-side states pending/firing are separate; only firing alerts reach Alertmanager.)

## Not verified
Exact response example; Alertmanager Service name (see prometheus-chart.md); the configuration docs page is "latest", may differ slightly from v0.35.0.
