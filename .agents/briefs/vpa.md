# VPA brief: chart `vertical-pod-autoscaler` 0.18.0 (appVersion 1.8.1)

Repo `https://kubernetes.github.io/autoscaler`. Chart dir: `kubernetes/autoscaler/vertical-pod-autoscaler/charts/vertical-pod-autoscaler`.
Checked on `master` where Chart.yaml = 0.18.0 / 1.8.1 (tag `vertical-pod-autoscaler-chart-0.18.0` not found; master may hold newer values than the 0.18.0 tarball, so run `helm show values` on the pinned chart before trusting `strategy`, `featureGates`, `extraObjects`).
Src: https://raw.githubusercontent.com/kubernetes/autoscaler/master/vertical-pod-autoscaler/charts/vertical-pod-autoscaler/{Chart.yaml,values.yaml,README.md}
README warning: "chart is currently under development and is not ready for production use".

## Install, recommender only
```yaml
# values.yaml (keys per chart values.yaml above)
updater:
  enabled: false
admissionController:
  enabled: false
recommender:
  enabled: true
  replicas: 1                 # default 2; 1 skips leader election (auto-on when replicas > 1)
  podDisruptionBudget:
    enabled: false            # default true, minAvailable 1 blocks node drain with 1 replica
  resources:                  # default {} (no requests, no limits)
    requests: { cpu: 50m, memory: 500Mi }
  extraArgs:
    - --recommender-interval=30s
    - --memory-saver=true
crds:
  enabled: true               # default; chart installs CRDs as templates
  keep: true                  # default; CRDs survive helm uninstall
```
Terraform: `helm_release` with `repository = "https://kubernetes.github.io/autoscaler"`, `chart = "vertical-pod-autoscaler"`, `version = "0.18.0"`.
Helm cmd (README): `helm repo add autoscalers https://kubernetes.github.io/autoscaler; helm upgrade -i vertical-pod-autoscaler autoscalers/vertical-pod-autoscaler`.
Notes:
- CRDs: yes, chart installs `verticalpodautoscalers` and `verticalpodautoscalercheckpoints` (README "Custom Resource Definitions"). `crds.keep: true` means a destroy leaves them; delete by hand to fully clean.
- Default resources: `{}` for all three components. Commented hints only: recommender req 50m/500Mi, lim 200m/1000Mi.
- Defaults: replicas 2 each, PDB on each, logLevel 4, probes on `/health-check` port `prometheus`.
- No admission controller means no webhook, no TLS secret.

## Recommender flags (1.8.1)
Src: https://github.com/kubernetes/autoscaler/blob/master/vertical-pod-autoscaler/docs/flags.md (release copy: .../blob/vertical-pod-autoscaler-1.8.1/vertical-pod-autoscaler/docs/flags.md)
| flag | default | use |
|-|-|-|
| `recommender-interval` | 1m0s | metrics fetch period |
| `memory-saver` | false | track only pods with a VPA |
| `storage` | checkpoint | `prometheus` or `checkpoint` |
| `history-length` | 8d | Prometheus history query, only with `--storage=prometheus` |
| `history-resolution` | 1h | same |
| `prometheus-address` | http://prometheus.monitoring.svc | same |
| `prometheus-cadvisor-job-name` | kubernetes-cadvisor | same |
| `cpu-histogram-decay-half-life` | 24h | sample weight decay |
| `memory-aggregation-interval` | 24h | peak memory window |
| `target-cpu-percentile` / `target-memory-percentile` | 0.9 / 0.9 | target |
| `recommendation-upper-bound-cpu-percentile` | 0.95 | upperBound |
| `pod-recommendation-min-cpu-millicores` / `-min-memory-mb` | 25 / 250 | pod floor |
| `use-external-metrics` | false | ALPHA, instead of metrics-server |
Live metrics source: metrics-server (resource metrics API). Default `checkpoint` storage keeps history in VPA checkpoint CRs, not Prometheus. No history flag is needed for a demo. metrics-server is required (AGENTS.md trap 5: kind needs `--kubelet-insecure-tls`).
Not found in docs: a flag that shortens the 24h half-life for demos beyond the ones above.

## VPA object, recommendation only
Src: https://raw.githubusercontent.com/kubernetes/autoscaler/vertical-pod-autoscaler-1.8.1/vertical-pod-autoscaler/docs/quickstart.md (and v1 types.go at same tag)
```yaml
apiVersion: autoscaling.k8s.io/v1
kind: VerticalPodAutoscaler
metadata:
  name: my-app-vpa
spec:
  targetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: my-app
  updatePolicy:
    updateMode: "Off"          # enum: Off|Initial|Recreate|InPlaceOrRecreate|InPlace|Auto (Auto deprecated)
  resourcePolicy:
    containerPolicies:
      - containerName: "*"
        controlledResources: ["cpu", "memory"]
```
Read: `kubectl get vpa my-app-vpa -o jsonpath='{.status.recommendation.containerRecommendations}'`; `kubectl describe vpa`.
Status fields (types.go, v1, tag vertical-pod-autoscaler-1.8.1), per `status.recommendation.containerRecommendations[]`:
- `containerName`
- `target`: recommended request (ResourceList cpu, memory)
- `lowerBound`: minimum, likely hurts performance below it
- `upperBound`: above it is likely waste
- `uncappedTarget`: target from usage only, ignores minAllowed/maxAllowed
Conditions: `RecommendationProvided`, `LowConfidence`, `NoPodsMatched`, `FetchingHistory`, `ConfigUnsupported`. kubectl columns: MODE, CPU, MEM, PROVIDED, AGE.
Time to first recommendation: docs say only "after about 5 minutes" for the hamster demo (quickstart). Loop is every `recommender-interval` (1m default). Confidence stays low for the first hours, so bounds are wide; a short demo should expect `LowConfidence`. Exact first-appearance time not documented.

## Compatibility
Src: https://raw.githubusercontent.com/kubernetes/autoscaler/master/vertical-pod-autoscaler/docs/installation.md
VPA 1.8.x: Kubernetes 1.36 to 1.38. 1.7.x: 1.35 to 1.37. 1.6.x: 1.34 to 1.36. kind `v1.37.0` is inside range.

## Breaking changes noted in docs (chart)
- Chart < 0.12.0: CRDs moved from `crds/` to templates; upgrade needs `--take-ownership` or manual labels. Not relevant to fresh install.
- `certGen` job and `admissionController.certGen.*` removed; Helm-generated TLS now default. Irrelevant when admission controller is off.
- `updater.extraArgs` default `--in-place-skip-disruption-budget=true`. Irrelevant when updater is off.

## Fallback: Fairwinds `vpa` chart
Src: https://raw.githubusercontent.com/FairwindsOps/charts/master/stable/vpa/Chart.yaml
Chart 5.2.1, appVersion 1.7.1 (older than 1.8.1; kubeVersion >= 1.28.0-0), bundles optional metrics-server subchart 3.14.0 (`metrics-server.enabled`). Values not scraped. Use only if the official chart fails.
