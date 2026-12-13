# Chapter 16: GitOps

You need chapters 13 and 14, and the namespace `platform` from chapter 02. After this chapter, the CPU request of a workload is one line in git. When someone changes the request by hand, Argo CD puts the cluster back to that line.

## Why

A request is a cost decision. In chapters 13 to 15 you set the rules around it: a policy, a quota and a budget. But a person with `kubectl` can still change a request in one command. Nobody reviews that change, and nobody knows who made it.

**GitOps** moves the decision to git. The request of a workload is a line in a file. A change to the line has an author and a review. Argo CD reads the file and makes the cluster equal to it. A change by hand is **drift**: the cluster no longer matches git. Argo CD shows the drift and puts the git value back.

## What

Terraform installs the platform in three releases, and Argo CD owns one workload: `reports` in the namespace `platform`.

| Part | What it does |
| :-- | :-- |
| `argocd-namespace` release | A local chart with one object, the namespace `argocd`. A release that makes its own namespace leaves it behind on a step down, and this one removes it. |
| `argocd` release | The `argo-cd` chart in the namespace `argocd`. Dex, notifications and the ApplicationSet controller are off. Four pods stay, with a 25m CPU request each. |
| `gitops-objects` release | A local chart (C9) with one `Application`, `platform-reports`. It waits for the `argocd` release, which owns the CRD. |
| `3-optimization/16-gitops/team/reports.yaml` | The manifest in git: a Deployment `reports` with `team: platform` and a request of 25m CPU and 32Mi. You do not edit it in this chapter. |

| File | What it does |
| :-- | :-- |
| `16-gitops.tf` | The three releases, and the variables `gitops_repo_url` and `gitops_revision`. |
| `3-optimization/16-gitops/values.yaml` | The settings of the `argo-cd` chart. |
| `3-optimization/16-gitops/namespace/` | The local chart of the namespace `argocd`. |
| `3-optimization/16-gitops/chart/` | The `Application`: automated sync with `prune` and `selfHeal`, and the finalizer that removes `reports` when the `Application` goes. |
| `3-optimization/16-gitops/check.sh` | Waits for `Synced` and `Healthy`, then changes the request by hand and times the heal. |

Argo CD reads `https://github.com/aolidev/finops-how-demos.git`, with no credential. It reads only what is pushed to `main`. To read another branch, pass `-var gitops_revision=<branch>`.

The manifest passes the policy of chapter 13 (it has a `team` label and requests). It counts in the quota of chapter 14: `platform` asks for 800m, and `reports` adds 25m to its 600m. CPU requests on the node rise by 125m: four Argo CD pods at 25m, and `reports` at 25m.

## How

1. Add Argo CD. The apply takes about 1 minute. Use the revision that you have pushed.

   ```bash
   terraform apply -var chapter=16 -var gitops_revision=k8s-m3/governance
   ```

   You should see `Plan: 3 to add, 0 to change, 0 to destroy`. If you built an earlier chapter with `-var fake_nodes=0` or another variable, add it here too. A variable that you leave out goes back to its default.

2. Run the check. It changes the request of `reports` and puts it back, so it takes about 1 minute.

   ```bash
   ./3-optimization/16-gitops/check.sh
   ```

   You should see 6 lines that start with `ok:`. The fifth says how long Argo CD took to put the request back. We measured 10 seconds.

3. Read the state of the `Application`.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl -n argocd get applications.argoproj.io
   ```

   You should see `platform-reports` with `Synced` and `Healthy`.

4. Make drift by hand. Watch the `Application` in one terminal, and change the request in another.

   ```bash
   kubectl -n argocd get applications.argoproj.io platform-reports -w
   ```

   ```bash
   kubectl -n platform set resources deployment reports --requests=cpu=100m
   ```

   You should see `OutOfSync` for a few seconds, then `Synced` again. Check the request:

   ```bash
   kubectl -n platform get deployment reports -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu}'
   ```

   You should see `25m`.

5. Open the page. Run this in a second terminal, and leave it open.

   ```bash
   kubectl -n argocd port-forward svc/argocd-server 8082:80
   ```

   Open http://localhost:8082. You need no password: anyone who reaches the page can read, and nobody can change anything.

6. Optional: change the request in git. You need a fork of the repository, because you cannot push to ours. Change `cpu: 25m` in `3-optimization/16-gitops/team/reports.yaml`, push it, and run:

   ```bash
   terraform apply -var chapter=16 -var gitops_repo_url=https://github.com/<you>/finops-how-demos.git -var gitops_revision=<your branch>
   ```

   The Argo CD docs say that it reads git every 120 seconds, plus up to 60 seconds of jitter. We did not measure this. So the new request arrives within about 3 minutes.

## Look for

- The line `cpu: 25m` in `3-optimization/16-gitops/team/reports.yaml`. This one line is a cost decision: 25m of a vCPU is about 2.50 USD a month.
- `Synced` and `OutOfSync`. `Synced` means that the cluster equals git. `OutOfSync` means that it does not.
- `Healthy` and `Progressing`. They tell you if the pods are ready. They do not compare the cluster with git.
- The time of the heal. Argo CD sees a change by hand at once, because it watches the cluster. A change in git waits for the next read of the repository.
- Kyverno and the quota stay on. In mode `Deny`, Kyverno refuses a manifest in git with no `team` label. The quota refuses a manifest that goes over it. Git does not bypass the controls of chapters 13 and 14.

## Notes

- Drift is a difference between what runs and what git says. `selfHeal: true` makes Argo CD remove it. `prune: true` makes Argo CD delete an object that you removed from git.
- Terraform installs the platform here. Argo CD owns one workload. In production, git also holds the policies, the quotas and the budget files, and Argo CD applies them all.
- Flux does the same work and has no page.
- The server runs plain HTTP inside the cluster (`server.insecure`). Anonymous read-only access (`users.anonymous.enabled`, `policy.default: role:readonly`) means that nobody types or stores a password. Argo CD still makes its own `admin` Secret in the cluster. It is not in this repository. Production turns anonymous access off and uses single sign-on.
- The chart has no switch for the ApplicationSet controller, so `applicationSet.replicas: 0` runs no pod.
- `crds.keep: false` removes the Argo CD CRDs with the release. The default keeps them.
- The finalizer `resources-finalizer.argocd.argoproj.io` makes Argo CD delete `reports` before the `Application` goes. Terraform removes `gitops-objects` first (`depends_on`), while Argo CD still runs, so no finalizer is stuck.
- Chapter 16 needs GitHub, as every chapter needs a chart repository. If GitHub is not reachable, the `Application` shows an error and Argo CD does not make `reports`.
- Go back to chapter 15 with `terraform apply -var chapter=15`. The namespace `argocd`, the CRDs and `reports` go. The step takes about 40 seconds, because Terraform waits for the finalizer.

## Versions

| Part | Version |
| :-- | :-- |
| `argo-cd` chart | 10.20.9 |
| Argo CD | v3.6.6 |
| Redis | 8.6.4-alpine |

## Sources

- Declarative setup, the `Application`: https://argo-cd.readthedocs.io/en/release-3.6/operator-manual/declarative-setup/
- Automated sync, prune and self-heal: https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/
- Resource health: https://argo-cd.readthedocs.io/en/release-3.6/operator-manual/health/
- Anonymous access (`argocd-cm`): https://raw.githubusercontent.com/argoproj/argo-cd/release-3.6/docs/operator-manual/argocd-cm.yaml
- Tested Kubernetes versions: https://argo-cd.readthedocs.io/en/stable/operator-manual/tested-kubernetes-versions/
- Chart `argo-cd`: https://github.com/argoproj/argo-helm/tree/main/charts/argo-cd
