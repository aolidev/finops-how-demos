# Brief: Cluster Autoscaler kwok provider (1.37)

Scraped 2026-12-11 with Firecrawl. Official sources only.

## G1 verdict: NO (condition 2 fails; 1 and 3 hold)
- (1) Chart takes `cloudProvider: kwok`: chart has `kwokConfigMapName` value, and the kwok provider README shows `--set cloudProvider=kwok`. But the chart `cloudProvider` doc lists only gce, aws, azure, magnum, clusterapi, civo, coreweave.
- (2) FAILS. Tag `cluster-autoscaler-1.37.0` of `kubernetes/autoscaler` has no `cluster-autoscaler/cloudprovider/kwok/` folder (listing has no kwok; tag 1.36.0 listing has it). README path at 1.37.0 is 404. Provider moved to `kubernetes-sigs/cluster-autoscaler` (`pkg/cloudprovider/kwok/`). That repo has no GitHub releases and its `kwok/` folder holds a Dockerfile and main.go: image is built by hand. No published v1.37.0 image proven to contain kwok (not inspected).
- (3) Helm only: not possible if (2) fails (needs clone + Go build + own image).
- Not verified: contents of image `registry.k8s.io/autoscaling/cluster-autoscaler:v1.37.0` (no registry access via Firecrawl). The no-kwok source tag is strong evidence the binary lacks it.

## Versions
- Chart `cluster-autoscaler` 9.61.0 on master, appVersion 1.37.0, default `image.tag: v1.37.0`, repo `https://kubernetes.github.io/autoscaler`. Source: https://raw.githubusercontent.com/kubernetes/autoscaler/master/cluster-autoscaler/charts/cluster-autoscaler/Chart.yaml
- NOT checked: `index.yaml` of the chart repo (429 rate limit, large). So 9.61.0 as the first chart with appVersion 1.37.x is unconfirmed; it is the master version.
- Chart values: https://raw.githubusercontent.com/kubernetes/autoscaler/master/cluster-autoscaler/charts/cluster-autoscaler/values.yaml

## Chart values
```yaml
cloudProvider: kwok                      # not in the documented list
kwokConfigMapName: "kwok-provider-config" # sets env KWOK_PROVIDER_CONFIGMAP
extraArgs:                               # chart defaults: logtostderr, stderrthreshold info, v 4
  scale-down-unneeded-time: 1m           # default 10m
  scale-down-delay-after-add: 1m         # default 10m
  # scale-down-delay-after-delete: 0s, scale-down-delay-after-failure: 3m,
  # scale-down-utilization-threshold: 0.5
rbac: {create: true, clusterScoped: true, serviceAccount: {create: true}}  # ClusterRole/Binding. Rules not scraped.
```
Flag names and defaults are from the commented lines of values.yaml (same URL). `kwok.install` is not a cluster-autoscaler chart value (not found). The kwok controller comes from the `kwok` chart (see kwok.md).

## kwok provider config (README on sigs repo)
Source: https://raw.githubusercontent.com/kubernetes-sigs/cluster-autoscaler/main/pkg/cloudprovider/kwok/README.md
- Chart installs ConfigMap `kwok-provider-config` (key = config) and sample nodes in `kwok-provider-templates`. Both namespaced to the CA pod (env `POD_NAMESPACE`).
```yaml
apiVersion: v1alpha1
readNodesFrom: configmap      # or: cluster
nodegroups:
  fromNodeLabelKey: "node.kubernetes.io/instance-type"   # or fromNodeAnnotationKey (not both)
nodes:
  skipTaint: true             # default false: else taint kwok-provider=true:NoSchedule
configmap:
  name: kwok-provider-templates
  key: kwok-config            # default: config
```
- Template ConfigMap: `kubectl create configmap kwok-provider-templates --from-file=templates=template-nodes.yaml` (README example; mind the `key` above).
- Template nodes need the label named by `fromNodeLabelKey`, else CA never scales up and logs no error. README does not name a `kwok-nodegroup` label: use any label key you set in `fromNodeLabelKey`.
- Provider sets: kubeletVersion fake, annotation `kwok.x-k8s.io/node: fake`, annotation `cluster-autoscaler.kwok.nodegroup/name`, providerID `kwok:<name>`.

## Not found
- Chart RBAC rules, the chart's kwok ConfigMap template text, the `kwok-nodegroup` label, `index.yaml`, a published image with kwok for 1.37.
- Fallback (unverified): tag 1.36.0 has the provider in-tree; a 1.36 image on K8s 1.37 is outside its support.
- PR https://github.com/kubernetes/autoscaler/pull/10799 (unmerged) confirms the new home. Issue https://github.com/kubernetes/autoscaler/issues/10105 tracks the 404 links.
