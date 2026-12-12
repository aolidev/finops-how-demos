# metrics-server Helm chart brief

Chart 3.14.0, app 0.9.0. Sources are at tag `metrics-server-helm-chart-3.14.0` of github.com/kubernetes-sigs/metrics-server.
- values: https://raw.githubusercontent.com/kubernetes-sigs/metrics-server/metrics-server-helm-chart-3.14.0/charts/metrics-server/values.yaml
- chart README: https://raw.githubusercontent.com/kubernetes-sigs/metrics-server/metrics-server-helm-chart-3.14.0/charts/metrics-server/README.md
- repo README: https://raw.githubusercontent.com/kubernetes-sigs/metrics-server/metrics-server-helm-chart-3.14.0/README.md

## Repo and chart

Repo `https://kubernetes-sigs.github.io/metrics-server/`, chart `metrics-server/metrics-server` (chart README, Installing the Chart).

```bash
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
helm upgrade --install metrics-server metrics-server/metrics-server --version 3.14.0
```

Terraform helm provider (the repo uses `hashicorp/helm ~> 3.3`; the `set`/`values` syntax is not from the sources above, check the helm provider docs):
```hcl
resource "helm_release" "metrics_server" {
  name       = "metrics-server"
  repository = "https://kubernetes-sigs.github.io/metrics-server/"
  chart      = "metrics-server"
  version    = "3.14.0"
  namespace  = "kube-system"
  values     = [yamlencode({ args = ["--kubelet-insecure-tls"] })]
}
```

## Args (values.yaml)

`defaultArgs` is kept. `args` (default `[]`) is appended to it.
```yaml
defaultArgs:   # default, do not override
  - --cert-dir=/tmp
  - --kubelet-preferred-address-types=InternalIP,ExternalIP,Hostname
  - --kubelet-use-node-status-port
  - --metric-resolution=15s
args: []
```
kind fix:
```yaml
args:
  - --kubelet-insecure-tls
```
- Flag meaning (repo README, Requirements and Configuration): kubelet cert must be signed by the cluster CA, or pass `--kubelet-insecure-tls`. It is for testing only.
- `apiService.insecureSkipTLSVerify: true` is a different setting. The chart README says it is not a proxy for the flag.

## Default resources

`resources.requests`: cpu `100m`, memory `200Mi`. No limits by default. `addonResizer.enabled: false`.

## Names and namespace

- Chart default install: no namespace set in README. `namespaceOverride` (default `""`) exists. The release goes to the Helm release namespace.
- Name: `nameOverride` and `fullnameOverride` default `""`. Release `metrics-server` gives Deployment, ServiceAccount and Service named `metrics-server` (the chart name equals the release name, so the usual fullname rule gives that; the template itself was not read).
- Service: type `ClusterIP`, port `443`, container port `10250`. Probes `/livez` and `/readyz`.
- `apiService.create: true` creates APIService `v1beta1.metrics.k8s.io`.
- `priorityClassName: system-cluster-critical`.
- Convention in the upstream manifests is `kube-system`. This was not confirmed in the chart README. Treat as a project choice.

## Read metrics through the API server

Repo README (request flow diagram): `GET /apis/metrics.k8s.io/v1beta1/pods`. Nodes use `/apis/metrics.k8s.io/v1beta1/nodes`.
```bash
kubectl get apiservice v1beta1.metrics.k8s.io          # AVAILABLE must be True
kubectl get --raw /apis/metrics.k8s.io/v1beta1/nodes | jq .
kubectl get --raw /apis/metrics.k8s.io/v1beta1/pods | jq .
kubectl get --raw /apis/metrics.k8s.io/v1beta1/namespaces/kube-system/pods | jq .  # namespaced path: not in the sources, standard Metrics API shape
```

## kubectl top

Repo README: the Metrics API is accessed by `kubectl top`. `kubectl top nodes` and `kubectl top pods -A` read the paths above. They fail until the APIService is available and the first scrape ran.

## Time to first metrics

- Scrape interval: `--metric-resolution=15s` (chart default), "collecting metrics every 15 seconds" (repo README).
- Readiness: `readinessProbe.initialDelaySeconds: 20`, period 10s.
- Estimate: about 20 to 60 s after the pod is Ready. This is an estimate, not stated in the docs.

## Compatibility

App 0.9.x supports Kubernetes 1.34+ with `metrics.k8s.io/v1beta1` (repo README, Compatibility Matrix). kind `v1.37.0` fits.

## Not found

- Exact documented time to first metrics.
- Default namespace in the chart. Fullname template not read.
- Breaking changes: the installed and target versions are the same, no changelog needed.
