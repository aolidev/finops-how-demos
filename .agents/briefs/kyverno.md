# Brief: Kyverno v1.20.0, chart `kyverno` 3.10.0

Repo `https://kyverno.github.io/kyverno/`. Read 2026-12-11 from kyverno.io (docs 1.20) and `release-1.20` branch of github.com/kyverno/kyverno.

## Facts

- Install page pins `helm install kyverno kyverno/kyverno --version 3.10.0 -n kyverno --create-namespace` and manifest `v1.20.0`: https://kyverno.io/docs/installation/methods/ . Chart `Chart.yaml` on the branch has placeholder `version: v0.0.0`, `kubeVersion: ">=1.25.0-0"`, so 3.10.0 = v1.20.0 is NOT confirmed from the chart index.
- Support: v1.20 supports Kubernetes v1.34 to v1.37 (others untested): https://kyverno.io/docs/installation/releases/ . Kubernetes 1.37 is OK.
- Default: four Deployments (admission, background, cleanup, reports), 1 replica each (`replicas: ~`). Kyverno namespace and `kube-system` are excluded from webhooks by default.
- Controllers: `backgroundController.enabled`, `cleanupController.enabled`, `reportsController.enabled`, `admissionController` (required). Background = generate/mutate-existing only. Background scans for reports run in the reports controller. Cleanup controller: cleanup policies only. Source: values.yaml and https://kyverno.io/docs/guides/reports/ .
- Default requests: admission container 100m / 128Mi (limit 384Mi mem), admission initContainer 10m / 64Mi; background, cleanup, reports each 100m / 64Mi (limit 128Mi mem). Set under `<controller>.resources` (admission: `admissionController.container.resources`, `admissionController.initContainer.resources`).
- Failure policy: no chart value. Set `spec.failurePolicy` (`Fail` default, or `Ignore`) per policy. Chart flag `features.forceFailurePolicyIgnore.enabled: true` forces `Ignore` for all. https://kyverno.io/docs/installation/customization/
- CRDs: `crds.install: true` (default); CRDs ship as chart dependency, so Helm uninstall removes them (not verified; no keep annotation found). `crds.groups.policies.validatingpolicies: true` default.
- Uninstall: `webhooksCleanup.enabled: true` (default) = Helm pre-delete hook Job (image `ghcr.io/kyverno/readiness-checker`) that deletes the webhook configurations. Hook image must be pullable. Manual recovery: delete the ValidatingWebhookConfigurations (https://kyverno.io/docs/installation/installation/#security-vs-operability).
- Scope of install page: https://kyverno.io/docs/installation/installation/ (page title Installation).
- Legacy kinds (`ClusterPolicy`, `Policy`, ...) are deprecated; chart `crds.groups.kyverno.*` toggles them. https://raw.githubusercontent.com/kyverno/kyverno/release-1.20/charts/kyverno/values.yaml

## Snippet 1: laptop values (values.yaml of chart 3.10.0, branch release-1.20)

```yaml
admissionController:
  replicas: 1
  container:
    resources:
      requests: { cpu: 25m, memory: 128Mi }
  initContainer:
    resources:
      requests: { cpu: 10m, memory: 64Mi }
reportsController:
  enabled: true
  replicas: 1
  resources:
    requests: { cpu: 25m, memory: 64Mi }
backgroundController:
  enabled: false
cleanupController:
  enabled: false
webhooksCleanup:
  enabled: true
```

Check with `helm template` before use: turning off controllers may need `features` flags too (not verified).

## Snippet 2: ValidatingPolicy, `policies.kyverno.io/v1` (stable in v1.20.0)

Source: https://kyverno.io/docs/policy-types/validating-policy/ and https://kyverno.io/docs/guides/reports/ (example `require-team-label`).

```yaml
apiVersion: policies.kyverno.io/v1
kind: ValidatingPolicy
metadata:
  name: require-team-label
spec:
  validationActions: [Audit]   # [Deny] blocks. Audit allows and writes report.
  failurePolicy: Ignore        # per policy; Fail is default
  evaluation:
    background:
      enabled: true
  matchConstraints:
    namespaceSelector:         # VAP field (superset), not shown in Kyverno docs: verify with a server dry-run
      matchExpressions:
        - { key: kubernetes.io/metadata.name, operator: In, values: [checkout, search] }
    resourceRules:
      - apiGroups: ['']
        apiVersions: ['v1']
        operations: ['CREATE', 'UPDATE']
        resources: ['pods']
  validations:
    - expression: has(object.metadata.labels) && has(object.metadata.labels.team)
      message: 'Pods must have a team label.'
```

Requests (CEL form from VAP; not shown on the Kyverno pages, verify on a cluster):
`object.spec.containers.all(c, has(c.resources) && has(c.resources.requests) && 'cpu' in c.resources.requests && 'memory' in c.resources.requests)`

## Reports

`kubectl get policyreport -A -o wide`, `kubectl get clusterpolicyreport`. API `wgpolicyk8s.io/v1alpha2`. One report per resource in its namespace: `scope` (resource), `results[]` (`policy`, `result` in pass/skip/fail/warn/error, `message`), `summary`. Failed list: `kubectl get policyreport -n NS -o json | jq '.items[] | {scope, failures: [.results[]? | select(.result=="fail")]}'`. Results appear after background scan (about a minute). Deny blocks are not in reports: use metrics and Events. https://kyverno.io/docs/guides/reports/

## Legacy note

`ClusterPolicy` (`kyverno.io/v1`) with `validationFailureAction: Audit|Enforce` still installs but is deprecated: use `ValidatingPolicy`.

## Not found

- arm64 images: no docs statement on multi-arch seen. Check `docker manifest inspect ghcr.io/kyverno/kyverno:v1.20.0` locally (images in values: `reg.kyverno.io/kyverno/...`).
- Chart 3.10.0 to app v1.20.0 mapping from the chart index; CRD keep annotation; `namespaceSelector` and requests CEL as Kyverno-doc examples.
- Whether the `webhooksCleanup` hook also covers `ValidatingPolicy` generated webhooks.
