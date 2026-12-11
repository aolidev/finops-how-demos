# Brief: Argo CD 3.6 (chart argo-cd 10.20.9)

Versions: chart `argo-cd` 10.20.9, appVersion v3.6.6, kubeVersion `>=1.25.0-0`, repo `https://argoproj.github.io/argo-helm`. Source (main): https://raw.githubusercontent.com/argoproj/argo-helm/main/charts/argo-cd/Chart.yaml. Not read from the repo index file, only from `main`. Pin `version = "10.20.9"` and check `helm search repo argo/argo-cd --versions`.
Kubernetes tested for 3.6: v1.37, v1.36, v1.35, v1.34. https://argo-cd.readthedocs.io/en/stable/operator-manual/tested-kubernetes-versions/

## Values (source: charts/argo-cd/values.yaml on main)
- `dex.enabled`, `notifications.enabled`: default true. Set false.
- `applicationSet`: NO `enabled` key. The Deployment template has no guard. Only `applicationSet.replicas` (default 1). Cannot be turned off by a value. `replicas: 0` is the nearest option and is NOT verified. https://raw.githubusercontent.com/argoproj/argo-helm/main/charts/argo-cd/templates/argocd-applicationset/deployment.yaml
- `redis.enabled: true` (single Redis, image `ecr-public.aws.com/docker/library/redis:8.6.4-alpine`). `redis-ha.enabled: false`. `redisSecretInit.enabled: true` (a one-shot hook Job, extra pod for a while).
- `replicas: 1` is the default for controller, server, repoServer, applicationSet.
- `resources: {}` default for `controller`, `server`, `repoServer`, `redis`, `dex`, `notifications`, `applicationSet`. No requests by default.
- `commitServer.enabled: false` default.
- `crds.install: true`, `crds.keep: true` (default): CRDs stay after `helm uninstall`. Set `crds.keep: false` to delete them.
- `configs.params."server.insecure": true` makes the server speak plain HTTP.
- Anonymous read-only (not in values.yaml; key from argocd-cm sample): `configs.cm."users.anonymous.enabled": "true"` and `configs.rbac."policy.default": role:readonly`. https://raw.githubusercontent.com/argoproj/argo-cd/release-3.6/docs/operator-manual/argocd-cm.yaml
- `configs.cm."timeout.reconciliation": 120s`, `"timeout.reconciliation.jitter": 60s` (defaults).

```yaml
# charts/argo-cd/values.yaml (10.20.9) keys
dex: { enabled: false }
notifications: { enabled: false }
redisSecretInit: { enabled: true }
controller: { replicas: 1, resources: { requests: { cpu: 25m } } }
server: { replicas: 1, resources: { requests: { cpu: 25m } } }
repoServer: { replicas: 1, resources: { requests: { cpu: 25m } } }
redis: { resources: { requests: { cpu: 25m } } }
applicationSet: { replicas: 0 }   # unverified, no enabled key
crds: { install: true, keep: false }
configs:
  params: { server.insecure: true }
  cm: { users.anonymous.enabled: "true" }
  rbac: { policy.default: role:readonly }
```
Note: `controller.replicas` exists (value line 789 area, StatefulSet for controller). Name check before use.

## Server service
`server.service`: type ClusterIP, `servicePortHttp: 80` (name `http`), `servicePortHttps: 443`. With release name `argocd`, service name is `argocd-server` (derived from the chart fullname rule, not scraped). API proxy path: `/api/v1/namespaces/argocd/services/http:argocd-server:80/proxy/`. Not tested.

## Application (https://argo-cd.readthedocs.io/en/release-3.6/operator-manual/declarative-setup/ and /user-guide/auto_sync/)
```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: platform-reports
  namespace: argocd
  finalizers: [resources-finalizer.argocd.argoproj.io]  # deletes managed resources with the app
spec:
  project: default
  source:
    repoURL: https://github.com/aolidev/finops-how-demos.git
    targetRevision: main
    path: kubernetes-tutorial/16-gitops/team
  destination:
    server: https://kubernetes.default.svc
    namespace: platform
  syncPolicy:
    automated: { prune: true, selfHeal: true }
```
Public repo needs no credential. `Application` namespace must be the Argo CD namespace. Add `syncOptions: [CreateNamespace=true]` only if `platform` does not exist (not in the fetched pages; check the sync-options page).

## Timing (https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/)
- Git poll: `timeout.reconciliation` 120s plus jitter up to 60s, so up to 3 min for a new commit.
- Self-heal: retry after 5 s by default (`--self-heal-timeout-seconds` of the application-controller). A live drift (`kubectl set resources`) is seen by the controller watch, not the poll, so revert is about 5 s plus sync time. Reasoned from the page, not measured.
- Auto sync runs only when OutOfSync. One attempt per commit and params, except with `selfHeal: true`.
- Prune off by default, `allowEmpty` off by default (empty target will not prune everything).

## Status
Sync values: `Synced`, `OutOfSync` (auto_sync page). Health: `Healthy`, `Progressing`, `Degraded`, `Suspended`, `Missing` (https://argo-cd.readthedocs.io/en/release-3.6/operator-manual/health/). Field paths `.status.sync.status` and `.status.health.status`: not confirmed on a scraped page.

## Create the Application from Terraform / Helm
- `argo-cd` chart: `extraObjects` list, rendered with `tpl` (https://raw.githubusercontent.com/argoproj/argo-helm/main/charts/argo-cd/templates/extra-manifests.yaml). Chicken and egg: CRD from same release. Helm may fail the first install, because `Application` kind is unknown at plan time.
- Separate chart: `argocd-apps` 2.0.10 (same repo). https://raw.githubusercontent.com/argoproj/argo-helm/main/charts/argocd-apps/Chart.yaml
- Plan uses a local chart `gitops-objects` after `argocd` (`depends_on`). Fits.

## Breaking changes 3.5 to 3.6 (https://argo-cd.readthedocs.io/en/release-3.6/operator-manual/upgrading/3.5-3.6/)
Helm 4.3.3 in 3.6.6 (external `$ref` in chart schemas fail). OTLP repo-server env var renamed. `resource.selectors`: filtered resources not applied. `ServerSideApply=true` uses server-side diff. None hit a fresh install with plain manifests.

## Not found
- arm64 for each image: the workflow takes `platforms` from the caller. Not confirmed. Run `docker manifest inspect` (plan T6 step 1) on argocd, redis, and `ghcr.io/dexidp/dex` is off.
- applicationSet off switch (see above).
- CRD status field paths on a scraped page.
