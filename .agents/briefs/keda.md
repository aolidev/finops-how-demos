# KEDA brief

Chart `keda` 2.21.1 (KEDA 2.21.x), repo `https://kedacore.github.io/charts`. Docs: keda.sh 2.21.
Not verified at tag: chart values were read from `main` of kedacore/charts, not the 2.21.1 tag. Run `helm show values kedacore/keda --version 2.21.1` to confirm.

## Kubernetes support
KEDA 2.21 is tested with Kubernetes v1.34 - v1.36 (N-2 rule). Source: https://keda.sh/docs/2.21/operate/cluster/#kubernetes-compatibility and https://keda.sh/docs/2.21/deploy/
RISK: this repo's kind image is v1.37.0, outside the tested window. No guarantee; test it.

## Install
Source: https://keda.sh/docs/2.21/deploy/
```bash
helm repo add kedacore https://kedacore.github.io/charts
helm repo update
helm install keda kedacore/keda --namespace keda --create-namespace
```
Terraform (helm provider syntax is not from KEDA docs; check provider brief):
```hcl
resource "helm_release" "keda" {
  name = "keda"; repository = "https://kedacore.github.io/charts"; chart = "keda"
  version = "2.21.1"; namespace = "keda"; create_namespace = true
}
```

## Values (source: https://raw.githubusercontent.com/kedacore/charts/main/keda/values.yaml)
- `crds.install: true` (default): chart installs the CRDs. Set false to manage CRDs yourself (`keda-2.xx.x-crds.yaml` from github.com/kedacore/keda releases, `kubectl apply`; see deploy page).
- `metricsServer.enabled: true`, `metricsServer.registerAPIService: true`.
- `webhooks.enabled: true` (default). Set `webhooks.enabled: false` to turn off the admission webhooks (values.yaml comment: it also disables webhook patching in the operator). The deploy page also offers a no-webhook YAML (`keda-2.21.0-core.yaml`).
- Default `resources` (same for all three; limits cpu 1, memory 1000Mi):

| Pod | key | requests |
| --- | --- | --- |
| operator | `resources.operator` | cpu 100m, memory 100Mi |
| metrics apiserver | `resources.metricServer` | cpu 100m, memory 100Mi |
| admission webhooks | `resources.webhooks` | cpu 100m, memory 100Mi |

Total requests, all on: 300m CPU, 300Mi.
Webhooks default `failurePolicy: Ignore`; annotation `validations.keda.sh/hpa-ownership: "false"` skips HPA ownership validation. Source: https://keda.sh/docs/2.21/operate/admission-webhooks/

Small-lab values:
```yaml
webhooks: { enabled: false }
```

## ScaledObject (keda.sh/v1alpha1)
Source: https://keda.sh/docs/2.21/reference/scaledobject-spec/
Defaults: `pollingInterval` 30 s; `cooldownPeriod` 300 s; `initialCooldownPeriod` 0; `minReplicaCount` 0; `maxReplicaCount` 100; `idleReplicaCount` ignored (only 0 supported, must be < min). HPA name default `keda-hpa-{scaled-object-name}` (`advanced.horizontalPodAutoscalerConfig.name`).
- `cooldownPeriod` applies only to the 1 -> 0 step, after the last active trigger. 1 -> N is the HPA.
- On create, KEDA scales the target to `minReplicaCount` at once.
- While replicas = 0, KEDA polls triggers every `pollingInterval`. For 1 -> N the HPA polls (kube-controller-manager sync period, default 15 s).
- `minReplicaCount >= 1` (without idleReplicaCount) means no scale to zero.

## Prometheus trigger
Source: https://keda.sh/docs/2.21/scalers/prometheus/
Required: `serverAddress`, `query` (must return one scalar/vector element), `threshold` (float string). Optional: `activationThreshold` (default 0, float), `namespace`, `customHeaders`, `ignoreNullValues` (default `true`: empty result is ignored; `"false"` errors when the target is lost), `queryParameters`, `unsafeSsl`, `timeout`.

Full example (shape from docs; values are placeholders to adapt):
```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: prometheus-scaledobject
  namespace: default
spec:
  scaleTargetRef:
    name: my-deployment
  pollingInterval: 30
  cooldownPeriod: 300
  minReplicaCount: 0
  maxReplicaCount: 10
  triggers:
  - type: prometheus
    metadata:
      serverAddress: http://<prometheus-host>:9090
      query: sum(rate(http_requests_total{deployment="my-deployment"}[2m]))
      threshold: '100'
      activationThreshold: '5.5'
```

## Scale to zero: activation vs scaling
Source: https://keda.sh/docs/2.21/concepts/scaling-deployments/#activating-and-scaling-thresholds
- Activation phase = 0 <-> 1, decided by KEDA operator: active when metric > `activationThreshold` (strictly greater; default 0 means active at 1 or more).
- Scaling phase = 1 <-> N, done by the HPA that KEDA creates (`keda-hpa-<name>`), using `threshold`.
- Activation wins over scaling: `threshold: 10`, `activationThreshold: 50`, metric 40 -> not active, scales to 0.
- If `minReplicaCount >= 1`, the scaler is always active; activation value is ignored.
- Annotation `autoscaling.keda.sh/force-activation: "true"` forces active (scales up from 0).

## Readiness / status
Source: https://github.com/kedacore/keda/blob/v2.21.0/apis/keda/v1alpha1/condition_types.go (raw: https://raw.githubusercontent.com/kedacore/keda/v2.21.0/apis/keda/v1alpha1/condition_types.go)
`.status.conditions[]` types: `Ready` (reason `ScaledObjectReady` when valid), `Active` (True when a trigger is active, i.e. workload above 0), `Fallback`, `Paused`, `HPAActive` (set once the HPA exists; reason `ScalingDisabled` while scaled to zero, status stays True). Initial state: Ready/Active/Fallback Unknown, Paused False.
```bash
kubectl get scaledobject <name> -n <ns> -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}'
kubectl get scaledobject <name> -n <ns> -o jsonpath='{.status.conditions[?(@.type=="Active")].status}'
kubectl get hpa keda-hpa-<name> -n <ns>
```
(jsonpath commands built from the condition type names; not copied from docs.)

## Not found / caveats
- No official kubectl/jsonpath snippet for conditions found; commands above are derived.
- Chart values from `main`, not tag 2.21.1. No changelog scraped between versions (no installed version to compare).
- Migration notes (keda.sh/docs/2.21/migration/) not scraped.
