# Brief: KWOK + Cluster Autoscaler kwok provider

Scraped 2026-12-11 with Firecrawl. Official sources only.

## Versions
- kwok chart `kwok` 0.3.0, appVersion v0.8.0 (main: https://raw.githubusercontent.com/kubernetes-sigs/kwok/main/charts/kwok/Chart.yaml).
- NOTE: the git tag `v0.8.0` still holds chart 0.2.0 / appVersion v0.7.0 (https://raw.githubusercontent.com/kubernetes-sigs/kwok/v0.8.0/charts/kwok/Chart.yaml). Chart 0.3.0 comes from `main`. Values below are from the `v0.8.0` tag (chart 0.2.0). Run `helm show values kwok/kwok --version 0.3.0` to confirm no drift. `stage-fast` 0.3.0 not scraped (only 0.2.0 at the v0.8.0 tag).
- cluster-autoscaler: latest found `cluster-autoscaler-1.37.0`, image `registry.k8s.io/autoscaling/cluster-autoscaler:v1.37.0` (built on Kubernetes deps v1.37.1). Source: https://github.com/kubernetes/autoscaler/releases?q=cluster-autoscaler-1.3

## kwok chart install
Source: https://raw.githubusercontent.com/kubernetes-sigs/kwok/v0.8.0/charts/kwok/README.md (also https://kwok.sigs.k8s.io/docs/user/kwok-in-cluster/)
```bash
helm repo add kwok https://kwok.sigs.k8s.io/charts/
helm upgrade --namespace kube-system --install kwok kwok/kwok
helm upgrade --install kwok kwok/stage-fast        # required: without it kwok does nothing
helm upgrade --install kwok kwok/metrics-usage     # optional
```
Charts: `kwok`, `stage-fast`, `metrics-usage`.

## kwok values (v0.8.0 tag, chart 0.2.0)
Source: https://raw.githubusercontent.com/kubernetes-sigs/kwok/v0.8.0/charts/kwok/values.yaml
```yaml
hostNetwork: true      # default false; chart comment: set true for a kind cluster
resources: {}          # default empty; set requests/limits yourself
replicas: 1
fullnameOverride: kwok-controller
image: {repository: registry.k8s.io/kwok/kwok, tag: ""}   # tag "" = chart appVersion
tolerations:           # default: control-plane + master NoSchedule
- {operator: Exists, effect: NoSchedule, key: node-role.kubernetes.io/control-plane}
```

## What stage-fast does
Source: https://kwok.sigs.k8s.io/docs/user/kwok-in-cluster/
- Installs default Stage CRs for pod and node: node heartbeat/Ready, pod Pending -> Running. Fits scheduling and autoscaling tests. Required, else fake nodes/pods do not change state.
- Node stage `node-initialize` fills status (conditions, addresses, nodeInfo, capacity/allocatable; default cpu 1k, memory 1Ti, pods 1M if unset): https://raw.githubusercontent.com/kubernetes-sigs/kwok/v0.8.0/kustomize/stage/node/fast/node-initialize.yaml
- Which nodes kwok manages: flags `--manage-all-nodes`, `--manage-nodes-with-annotation-selector=kwok.x-k8s.io/node=fake`, `--manage-nodes-with-label-selector=...`, `--manage-single-node=<name>`. Source: https://kwok.sigs.k8s.io/docs/user/kwok-manage-nodes-and-pods/

## Fake Node and pod (verbatim from docs)
Source: https://kwok.sigs.k8s.io/docs/user/kwok-manage-nodes-and-pods/
```yaml
apiVersion: v1
kind: Node
metadata:
  annotations:
    node.alpha.kubernetes.io/ttl: "0"
    kwok.x-k8s.io/node: fake
  labels:
    beta.kubernetes.io/arch: amd64
    beta.kubernetes.io/os: linux
    kubernetes.io/arch: amd64
    kubernetes.io/hostname: kwok-node-0
    kubernetes.io/os: linux
    kubernetes.io/role: agent
    node-role.kubernetes.io/agent: ""
    type: kwok
  name: kwok-node-0
spec:
  taints:
  - effect: NoSchedule
    key: kwok.x-k8s.io/node
    value: fake
status:
  allocatable: {cpu: 32, memory: 256Gi, pods: 110}
  capacity:    {cpu: 32, memory: 256Gi, pods: 110}
  nodeInfo: {architecture: amd64, kubeletVersion: fake, kubeProxyVersion: fake, operatingSystem: linux}
  phase: Running
```
Docs say the status can be any value. Pod side: docs use nodeAffinity `type In [kwok]` (a `nodeSelector: {type: kwok}` is the same match) plus toleration:
```yaml
spec:
  nodeSelector: {type: kwok}
  tolerations:
  - {key: "kwok.x-k8s.io/node", operator: "Exists", effect: "NoSchedule"}
  containers: [{name: fake-container, image: fake-image}]
```
(nodeSelector form is my shortening; the docs page shows nodeAffinity.)

## Metrics for fake nodes (cadvisor)
Sources: https://kwok.sigs.k8s.io/docs/user/metrics-configuration/ , https://kwok.sigs.k8s.io/docs/user/resource-usage-configuration/
- No kubelet runs on a fake node. kwok serves simulated endpoints only if a `Metric` CR defines them; `Metric` can simulate `/metrics`, `/metrics/resource`, `/metrics/probe`, `/metrics/cadvisor` (path must start with `/metrics`, `{nodeName}` is substituted).
- Out of the box, docs list only `/metrics/resource` (chart `metrics-usage`). Default usage: cpu 1m, memory 1Mi per container. Override per pod with annotations `kwok.x-k8s.io/usage-cpu`, `kwok.x-k8s.io/usage-memory`.
- Node annotation `metrics.k8s.io/resource-metrics-path: "/metrics/nodes/<nodeName>/metrics/resource"` points metrics-server (>= 0.7.0) to it. kwok serves it at `/metrics/nodes/{nodeName}/metrics/resource`.
- Not found in docs: a default cadvisor Metric CR. Treat cadvisor data (`container_*`) for fake nodes as absent unless we write a `Metric` CR with `path: /metrics/nodes/{nodeName}/metrics/cadvisor`. kube-state-metrics objects (pods/nodes via API) still exist, since they are API objects. Verify on the cluster.

## Cluster Autoscaler, kwok provider (tag cluster-autoscaler-1.35.0)
Sources: https://github.com/kubernetes/autoscaler/blob/cluster-autoscaler-1.35.0/cluster-autoscaler/cloudprovider/kwok/README.md , chart ConfigMap https://raw.githubusercontent.com/kubernetes/autoscaler/cluster-autoscaler-1.35.0/cluster-autoscaler/charts/cluster-autoscaler/templates/configmap.yaml
```bash
helm repo add cluster-autoscaler https://kubernetes.github.io/autoscaler
helm upgrade --install ca cluster-autoscaler/cluster-autoscaler -n kube-system \
  --set cloudProvider=kwok \
  --set image.repository=registry.k8s.io/autoscaling/cluster-autoscaler \
  --set image.tag=v1.37.0 \
  --set autoDiscovery.clusterName=kind-kind     # fake value, kwok provider ignores it
```
- Requires kwok installed first (kwok chart + stage-fast above). Needs env `POD_NAMESPACE` in the CA Deployment and `--cloud-provider=kwok`; the chart sets them.
- Chart (1.35.0) creates two ConfigMaps in the release namespace: `kwok-provider-config` (key `config`) and `kwok-provider-templates` (key `templates`, a `v1 List` of Node objects; samples are kind-like nodes, replace them). Name of the first is overridable: value `kwokConfigMapName`.
- Provider config fields (README): `apiVersion: v1alpha1`, `readNodesFrom: configmap|cluster`, `nodegroups.fromNodeLabelKey` or `fromNodeAnnotationKey` (one only), `nodes.skipTaint`, `nodes.gpuConfig`, `configmap.name`/`key`. Chart default group label is `kwok-nodegroup`. If the label is missing on template nodes, CA does not scale up and logs no error.
- Chart default config has `kwok: {}`, meaning CA downloads and installs the latest kwok from GitHub itself. To use our Helm kwok set `kwok: {install: false}` (comment in the chart ConfigMap).
- Provider changes every template node: annotation `kwok.x-k8s.io/node: fake`, `providerID: kwok:<name>`, kubeletVersion `fake`, and adds taint `kwok-provider=true:NoSchedule` unless `nodes.skipTaint: true`. Pods must tolerate that taint.
- RBAC (chart master clusterrole.yaml, https://raw.githubusercontent.com/kubernetes/autoscaler/master/cluster-autoscaler/charts/cluster-autoscaler/templates/clusterrole.yaml): for `nodes` verbs watch/list/get/update, plus `create` and `delete` when `cloudProvider=kwok`. Chart sets this with `rbac.create=true`. Also `configmaps` and `leases` rules exist.
- kwok provider does not drain on delete; pods go Pending in 1-2 min.
- Not supported: node groups from `kubernetes/hostname` label.

## Version applicability
- kwok v0.8.0 / chart 0.3.0: all kwok sections above (values from tag v0.8.0, chart 0.2.0).
- CA 1.35.0: README and ConfigMap text above were scraped at this tag.
- CA 1.37.0: only release notes and image tag verified. Release notes list no kwok change; they do list Kubernetes deps v1.37.1. Not verified: 1.37.0 chart ConfigMap and README for the kwok provider (diff against 1.35.0 not checked). The RBAC rule was read from `master`, not from the 1.37.0 tag.
- Chart name `cluster-autoscaler/cluster-autoscaler` chart version for 1.37 not found; pin with `helm search repo cluster-autoscaler/cluster-autoscaler --versions` and check appVersion 1.37.0.

## Breaking changes
- kwok: chart on `main` moved 0.2.0/v0.7.0 -> 0.3.0/v0.8.0. kwok changelog v0.7.0 to v0.8.0 NOT scraped.
- CA 1.37.0: CapacityQuota CRD moves to `autoscaling.x-k8s.io/v1beta1` (v1alpha1 deprecated). Not used by kwok flow.
