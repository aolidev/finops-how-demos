# Goldilocks Helm chart brief

Chart 11.3.2, appVersion `v4.16.3` (Chart.yaml), but values.yaml `image.tag` is `v4.16.5` (the tag the chart really runs). Sources are `master` of github.com/FairwindsOps/charts and github.com/FairwindsOps/goldilocks, read 2026-12-11. Master shows chart 11.3.2, so it matches the pin. Not read at a tag.
- Chart.yaml: https://raw.githubusercontent.com/FairwindsOps/charts/master/stable/goldilocks/Chart.yaml
- values: https://raw.githubusercontent.com/FairwindsOps/charts/master/stable/goldilocks/values.yaml
- chart README: https://raw.githubusercontent.com/FairwindsOps/charts/master/stable/goldilocks/README.md
- controller flags and labels: https://goldilocks.docs.fairwinds.com/advanced/

## Repo and install
Repo `https://charts.fairwinds.com/stable`, chart `goldilocks` (chart README, Installation). Image `us-docker.pkg.dev/fairwinds-ops/oss/goldilocks:v4.16.5`, pullPolicy `Always` (values.yaml).

```bash
helm repo add fairwinds-stable https://charts.fairwinds.com/stable
helm install goldilocks fairwinds-stable/goldilocks --namespace goldilocks --version 11.3.2
```

Terraform (repo uses `hashicorp/helm ~> 3.3`; the resource syntax is NOT from these sources, check the helm provider brief):
```hcl
resource "helm_release" "goldilocks" {
  name       = "goldilocks"
  repository = "https://charts.fairwinds.com/stable"
  chart      = "goldilocks"
  version    = "11.3.2"
  namespace  = "goldilocks"
  values = [yamlencode({
    vpa            = { enabled = false }   # default already false
    "metrics-server" = { enabled = false } # default already false
    controller = { flags = { "on-by-default" = "true", "exclude-namespaces" = "kube-system,goldilocks" } }
    dashboard  = { replicaCount = 1 }
  })]
}
```
Source for values: values.yaml above. Both subcharts default `enabled: false`, so an existing VPA is used with no override. Chart README: "hard requirement on VPA being installed"; VPA recommender and CRDs must exist first.

## Controller flags
`controller.flags` is a map; the template renders each entry as `--<name>=<value>` after `/goldilocks controller -v<logVerbosity>` (templates/controller-deployment.yaml). values.yaml comment: set `on-by-default: true` to watch all namespaces. `dashboard.flags` takes the same (set `on-by-default` there too so the namespace list shows every namespace).
Controller flags (docs /advanced/): `--on-by-default`, `--include-namespaces` (added to labelled ones), `--exclude-namespaces` (comma list, used with on-by-default), `--ignore-controller-kind` (e.g. `Job,CronJob`), `--metrics-port` (default 8080).

## Namespace label (vpa.go namespaceIsManaged, docs /advanced/)
- `kubectl label ns <ns> goldilocks.fairwinds.com/enabled=true` turns a namespace on. Label wins over flags.
- Order in code: label present: value true/false decides (bad value = false). No label: in `include-namespaces` = on; in `exclude-namespaces` = off; else `on-by-default`.
- So `enabled=false` label also excludes a namespace under on-by-default.
- Namespace turns unmanaged: controller deletes its VPAs there.
- Source: https://raw.githubusercontent.com/FairwindsOps/goldilocks/master/pkg/vpa/vpa.go

## VPA objects (vpa.go getVPAObject)
One VPA per top-level controller (Deployment, StatefulSet, DaemonSet, ...; Pods without controller skipped), name `goldilocks-<controller name>`, in the workload namespace, `targetRef` = the controller, `updatePolicy.updateMode` = `Off` by default. Override per namespace label or workload annotation/label `goldilocks.fairwinds.com/vpa-update-mode` (`off|initial|recreate|auto`...). Labels on the VPA come from `utils.VPALabels` (value not read). Dangling VPAs are deleted.
```bash
kubectl get vpa -A
kubectl get vpa -n <ns> goldilocks-<deployment> -o jsonpath='{.status.recommendation}'
```

## Dashboard
- Service name `{{fullname}}-dashboard`. fullname = release name if it contains "goldilocks", else `<release>-goldilocks`. Release `goldilocks` gives `goldilocks-dashboard` in the release namespace. (templates/dashboard-service.yaml, _helpers.tpl)
- Service port `80` (`dashboard.service.port`), name `http`, targetPort `http` = container port `8080`. type ClusterIP.
- Source: https://raw.githubusercontent.com/FairwindsOps/charts/master/stable/goldilocks/templates/dashboard-service.yaml
- Routes (pkg/dashboard/router.go, under `dashboard.basePath`, default `/`): `/health`, `/healthz`, `/static/*`, `/dashboard`, `/dashboard/{namespace}`, `/namespaces`, `/api/{namespace}` (JSON summary). `/` answers 301 to `/namespaces`.
- Source: https://raw.githubusercontent.com/FairwindsOps/goldilocks/master/pkg/dashboard/router.go
- Query params `costPerCPU` and `costPerGB` (both) add cost fields (dashboard.go).
- Proxy URL via API server (path shape from Kubernetes service proxy; see kubernetes-service-proxy.md brief):
  `/api/v1/namespaces/goldilocks/services/goldilocks-dashboard:80/proxy/dashboard/<ns>`
  and JSON: `.../proxy/api/<ns>`.
- Proxy caveat, UNVERIFIED: the HTML may link `/static/...` and `/namespaces` with absolute paths from the basePath. Behind the proxy these hit the API server root. Test in browser; fix would be `dashboard.basePath: /api/v1/namespaces/goldilocks/services/goldilocks-dashboard:80/proxy/` (flag `--base-path`, trailing slash added). `/api/<ns>` JSON is the safe check for scripts.
- `dashboard.excludeContainers` default `linkerd-proxy,istio-proxy`. Per workload: label `goldilocks.fairwinds.com/exclude-containers=a,b`.

## Default resources (values.yaml)
- controller.resources: requests cpu 25m, memory 256Mi, limits `{}`.
- dashboard.resources: requests cpu 25m, memory 256Mi, limits `{}`.
- dashboard.replicaCount default 2; controller replicas fixed 1.
- (Raw manifest in repo hack/ uses 32Mi, not the chart.)

## Breaking changes (chart README)
v9 to v10: metrics-server subchart moved from bitnami to kubernetes-sigs. v6 to v7: VPA subchart major bump. Chart 11.x notes: none in README. Images moved to us-docker.pkg.dev at app v4.15.0; tags immutable, no floating `v4`.

## Not found
- Chart-tag-pinned sources (master only).
- Proxy-safe behaviour of dashboard HTML assets (no doc).
- `goldilocks.docs.fairwinds.com` /controller/, /dashboard/ pages are 404; /installation/ not read.
