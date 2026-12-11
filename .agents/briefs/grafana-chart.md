# Grafana Helm chart brief

Pin: chart `grafana` **15.0.0**, appVersion **13.4.0** (latest in repo index, 2026-12-10). Source: https://grafana-community.github.io/helm-charts/index.yaml . Chart `kubeVersion: ^1.25.0-0` (cluster 1.37 ok).
Repo: `helm repo add grafana-community https://grafana-community.github.io/helm-charts`; `helm install grafana grafana-community/grafana --version 15.0.0 -f values.yaml`.
Values source: https://raw.githubusercontent.com/grafana-community/helm-charts/main/charts/grafana/values.yaml (main, not tag-pinned; check vs 15.0.0 on first install). README: https://raw.githubusercontent.com/grafana-community/helm-charts/main/charts/grafana/README.md

## Breaking changes (README "Upgrading")
- 15.0.0: sidecars no longer get admin creds (`REQ_USERNAME`/`REQ_PASSWORD`/`REQ_URL`); reload via `sidecar-reload.py`. `helm.sh/chart` label removed from pod template.
- Chart ships `values.schema.json`: wrong types are rejected (quote `image.tag: "11.2"`, label values as strings). Undeclared keys still accepted.
- 10.0.0: alerting files are templated. 7.0.0: `global.image.registry` -> `global.imageRegistry`.
- Chart repo moved from grafana.github.io/helm-charts to grafana-community (this repo).

## Service
`service.type: ClusterIP`, `service.port: 80`, `targetPort: 3000`, `portName: service`. Service name = release name when it contains "grafana" (else `<release>-grafana`) - standard fullname helper, not scraped; verify with `kubectl get svc`.

## Datasource (provisioned)
```yaml
datasources:
  datasources.yaml:
    apiVersion: 1
    datasources:
      - name: Prometheus
        type: prometheus
        uid: prometheus
        url: http://prometheus-server.monitoring.svc
        access: proxy
        isDefault: true
```
(shape from values.yaml comments)

## Dashboards from values
```yaml
dashboardProviders:
  dashboardproviders.yaml:
    apiVersion: 1
    providers:
      - name: default
        orgId: 1
        folder: ""
        type: file
        disableDeletion: false
        editable: true
        options: {path: /var/lib/grafana/dashboards/default}
dashboards:
  default:            # must equal provider name
    inline-one:
      json: |
        {"title":"x","uid":"inline-one","panels":[]}
    from-file:
      file: dashboards/custom-dashboard.json   # path relative to chart, via helm --set-file / packaged files
```
Also supported keys: `gnetId`+`revision`+`datasource`, `url`. Note: `file:` reads from the chart dir, so for an external values repo use `json:` or sidecar ConfigMaps (`sidecar.dashboards.enabled`, label `grafana_dashboard`).

## Auth: anonymous viewer vs admin secret
```yaml
grafana.ini:
  auth.anonymous:
    enabled: true
    org_role: Viewer
```
Doc: https://grafana.com/docs/grafana/latest/setup-grafana/configure-access/configure-authentication/anonymous-auth/ (`[auth.anonymous] enabled, org_name, org_role=Viewer`). Anonymous cannot call write APIs. Admin still exists.
Keep password out of git: default (neither `adminPassword` nor `admin.existingSecret` set) = chart generates a random Secret (name = fullname, keys `admin-user`/`admin-password`) and keeps it via `lookup`. Read it:
`kubectl get secret grafana -o jsonpath='{.data.admin-password}' | base64 -d`
Or pre-create and reference: `admin: {existingSecret: grafana-admin, userKey: admin-user, passwordKey: admin-password}`. Caveat: password applies only on first start with empty DB; with `helm template` (no lookup) it changes each render. https://raw.githubusercontent.com/grafana-community/helm-charts/main/charts/grafana/README.md

## HTTP API
- `GET /api/health` -> `{"commit":..,"database":"ok","version":..}`, no auth. https://grafana.com/docs/grafana/latest/developers/http_api/other/
- `GET /api/datasources` needs `datasources:read` (Bearer SA token or basic admin; anonymous Viewer: unverified). https://grafana.com/docs/grafana/latest/developer-resources/api-reference/http-api/api-legacy/data_source/
- `/api/dashboards/uid/<uid>`: NOT verified; legacy page 404 on scrape. The new API page says it replaces legacy: `GET /apis/dashboard.grafana.app/v1/namespaces/default/dashboards/<uid>`. https://grafana.com/docs/grafana/latest/developer-resources/api-reference/http-api/dashboard/
