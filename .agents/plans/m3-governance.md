# Milestone m3-governance: the Kubernetes FinOps tutorial, chapters 13 to 16

Written 2026-12-11 by the architect. Branch `k8s-m3/governance`, cut from `k8s-m2/optimization` after milestone 2 is complete (chapters 10 and 11 merged, REC-2057 and REC-2058 done). Linear milestone: K8S-M3 (the main session creates it and gives each ticket REC-2059 to REC-2066 its REC number). The main session commits this file on the milestone branch.

Contracts C1 to C8 (`.agents/plans/m1-chapters.md`) and C9 to C13 (`.agents/plans/m2-optimization.md`) apply to every ticket here. This plan adds C14 to C18 and changes lines of C2, C6, C8, C10 and C11.

**Chapter numbers.** Chapter 13 (cluster-autoscaler) of milestone 2 was cancelled: gate G1 failed (`.agents/briefs/cluster-autoscaler-kwok.md`). The number 13 is free. Milestone 3 starts at 13, because a tutorial that goes from 12 to 14 makes the learner look for a missing chapter. Every line of the milestone 2 plan that names `13-cluster-autoscaler`, `ca-demo` or REC-2056 is void.

## Milestone header

**Working unit.** The Terraform root `kubernetes-tutorial/`. Each new chapter is one `NN-slug/` folder, with `NN-slug.tf` beside it when the chapter installs a release.

**Must land.**

- Chapters 13 to 15. Each chapter applies with `-var chapter=N`, has a check that exits 0, and has a README (C5).
- Chapter 16 lands only if gate G2 passes (C18). If the gate fails, the milestone is complete with chapter 15, and the main session reopens REC-2059 for two lines (bound 15, no row 16).
- `variables.tf` accepts `chapter` 1 to 16. The tutorial `README.md` has rows 13 to 16.
- The alert of chapter 06 still fires at rest (see Resource budget).
- The published lab has no change: `git diff --stat main -- container-cost-allocation/` prints nothing.
- No new Terraform provider: `git diff --stat main -- kubernetes-tutorial/versions.tf kubernetes-tutorial/.terraform.lock.hcl` prints nothing.
- No credential in the repository: `grep -rniE 'password|token|secret' 13-policy* 14-quotas* 15-budgets* 16-gitops*` finds no value.

**Demo.** From `kubernetes-tutorial/`, with chapters 01 to 12 applied. Before the merge to `main`, add `-var gitops_revision=k8s-m3/governance` at chapter 16 (C18).

```bash
for n in 13 14 15 16; do
  terraform apply -auto-approve -var chapter=$n
  ./$n-*/check.sh
done
terraform apply -auto-approve -var chapter=16 -var orphan_team=platform -var policy_action=Deny
./13-policy/check.sh          # the same check passes in Audit and in Deny
terraform destroy -auto-approve
```

**Design.** Milestones 1 and 2 show cost and lower it. Milestone 3 keeps it low with four controls, from hard to soft: a rule at the door (13), a hard cap (14), a soft cap with an alert (15), and git as the one place where cost settings live (16). Only chapters 13 and 16 install a service. Chapter 14 is one local chart. Chapter 15 is two values files. The four teams of chapter 02 keep their Deployments and their numbers.

## Chapters

| No | Folder | One idea | Service (chart, version) | Simulated |
| :-- | :-- | :-- | :-- | :-- |
| 13 | `13-policy` | A rule at the door: a pod with no `team` label or no request does not get in. Audit first, then deny. | `kyverno` 3.10.0 (Kyverno v1.20.0) | The offender: a workload `orphan` with no label and no request. |
| 14 | `14-quotas` | A quota caps the requests of a team. Requests times price is the most that the team can cost. | None. Local chart: ResourceQuota and LimitRange. | Nothing. |
| 15 | `15-budgets` | A budget is one number for each team. An alert tells you when the cost goes over it. | None. Values for Prometheus and Grafana. | The month: cost is the run rate (cost per hour times 730). |
| 16 | `16-gitops` | Cost settings live in git. A change by hand is drift, and Argo CD removes it. | `argo-cd` 10.20.9 (Argo CD v3.6.6) | Nothing. Argo CD reads the public repository. |

Order: as in the milestone 1 plan. Reasons: a quota on requests needs pods that have requests, and a budget for each team needs pods that have a `team` label, so policy is first. The hard cap is before the soft cap, because the budget panel shows the quota as the cost ceiling. GitOps is last: its workload passes the policy and the quota, which shows the three controls at work on a change from git.

## Facts checked today (Firecrawl, official sources)

| Fact | Source |
| :-- | :-- |
| Kyverno v1.20 (November 2026) supports Kubernetes v1.34 to v1.37. | `kyverno.io/docs/installation/releases/` |
| The install page pins chart `kyverno` 3.10.0, repository `https://kyverno.github.io/kyverno/`. Four Deployments by default (admission, background, cleanup, reports), one replica each. In chart 3.10.0 the Kyverno namespace is excluded and the webhook `namespaceSelector` excludes `kube-system`. | `kyverno.io/docs/installation/` |
| `ValidatingPolicy`, `policies.kyverno.io/v1`, is stable in v1.20.0. Fields: `validationActions` (`Audit`, `Deny`), `matchConstraints`, `validations` (CEL), `autogen.podControllers`, `evaluation.background`. Background scans run on a period and when a policy is made or changed. Results go to PolicyReports. | `kyverno.io/docs/policy-types/validating-policy/` |
| The v1.20.0 release notes add a gate for legacy policy kinds and remove the legacy `ClusterPolicy` tests. So this plan uses `ValidatingPolicy`, not `ClusterPolicy`. | `github.com/kyverno/kyverno/releases/tag/v1.20.0` |
| Not checked: that chart 3.10.0 has appVersion v1.20.0 (`Chart.yaml` at the tag holds a placeholder), the report kind and API group, the values that turn a controller off. The brief gives them. | |
| Argo CD 3.6 is tested on Kubernetes v1.37, v1.36, v1.35 and v1.34. | `argo-cd.readthedocs.io/en/stable/operator-manual/tested-kubernetes-versions/` |
| Chart `argo-cd` 10.20.9, appVersion v3.6.6, `kubeVersion >=1.25.0-0`. Repository `https://argoproj.github.io/argo-helm`. Read on `main`: the brief confirms that 10.20.9 is in the chart index. | `argoproj/argo-helm`, `charts/argo-cd/Chart.yaml` |
| The repository `aolidev/finops-how-demos` is public. Argo CD can read it over HTTPS with no credential. | `gh repo view aolidev/finops-how-demos --json visibility` (run today: `PUBLIC`) |

## Shared contracts

All paths are relative to `kubernetes-tutorial/`.

### Changes to earlier contracts

- **C2 rule 3, one exception.** REC-2059 edits `05-grafana.tf` once, for C14. No other ticket edits a file of chapters 01 to 12.
- **C2 rule 5, folder names.** `13-policy`, `14-quotas`, `15-budgets`, `16-gitops`.
- **C2 rule 6, releases and namespaces.** `kyverno` in `kyverno`. `policy-objects` (local chart) with the demo namespace `policy-demo`. `team-quotas` (local chart) in `default`: its templates name the four team namespaces, as the `teams` chart does. `argocd` in `argocd`. `gitops-objects` (local chart) in `argocd`.
- **C2 files, variables.** `13-policy.tf` declares `policy_action` and `orphan_team`. `16-gitops.tf` declares `gitops_repo_url` and `gitops_revision`. A variable that you leave out of an apply goes back to its default: the tutorial `README.md` says so (REC-2059).
- **C6, local ports.** Argo CD page: 8082.
- **C8, one cluster lane at a time.** Two kind clusters at once starved the API server in milestone 2. In this milestone at most one lane has a cluster. A lane still sets `TF_VAR_cluster_name=finops-t<ticket number>` and destroys its cluster before the next wave starts.
- **C10, checks that act.** Checks 13 and 14 send probe pods with `kubectl run --dry-run=server`: the API server runs admission and stores nothing. Check 16 changes one request in the namespace `platform` and sets a `trap` that puts it back. Check 15 only reads.
- **C11, team namespaces.** Milestone 3 adds objects to the four team namespaces: a ResourceQuota and a LimitRange in each (14), and one Deployment `reports` in `platform` (16). It never changes the four Deployments of chapter 02 or their requests.

### C14. Grafana dashboards from later chapters

`05-grafana.tf` loads every dashboard file up to `var.chapter`, the same way as C3. The key is the `uid` of the dashboard, so the values of chapter 05 do not change.

```hcl
locals {
  # A chapter adds a dashboard in <NN-slug>/dashboard.json. Files load up to var.chapter.
  grafana_dashboards = {
    for f in fileset(path.module, "[0-9][0-9]-*/dashboard.json") :
    jsondecode(file("${path.module}/${f}")).uid => { json = file("${path.module}/${f}") }
    if parseint(substr(f, 0, 2), 10) <= var.chapter
  }
}
# in helm_release.grafana:  yamlencode({ dashboards = { default = local.grafana_dashboards } })
```

A dashboard of a later chapter has its own `uid` and its own file. No chapter edits `05-grafana/dashboard.json`. Not checked on Terraform 1.17.1 yet: REC-2059 does it.

### C15. Prometheus rules from later chapters

Helm merges maps and replaces lists. `serverFiles."alerting_rules.yml".groups` is a list, and chapter 06 owns it. A later chapter that writes this key deletes the rule `IdleCpuShareHigh`. So a chapter after 06 puts its rule groups in `serverFiles."recording_rules.yml".groups` in its own `prometheus-values.yaml` (C3). The chart loads that file by default (`.agents/briefs/prometheus-chart.md`, `rule_files`), and one Prometheus rule file can hold recording rules and alert rules. In this milestone only chapter 15 writes it. `extraScrapeConfigs` is a string that chapter 04 owns: no chapter here writes it.

### C16. Governed namespaces and workloads that comply

- The two policies of chapter 13 match Pods in a list of namespaces in `13-policy/chart/values.yaml`: `checkout`, `search`, `data`, `platform`, `policy-demo`. Reason: the services of chapters 01 to 12 and the demo workloads `hpa-demo` and `keda-demo` have no `team` label (milestone 2, R10), and no ticket can edit them. A cluster-wide rule in mode Deny would stop the next Prometheus pod.
- The platform services stay in `__unallocated__`. The README of chapter 13 shows this with `aggregate=namespace` and says what production does (match all namespaces, give the platform an owner label, record each exemption).
- Every pod that milestone 3 adds to a governed namespace has a `team` label and CPU and memory requests. The label value is `platform`: a fifth `team` value breaks the check of chapter 05 (it wants exactly 4 series).
- A workload that milestone 3 adds to a team namespace has a name that sorts after the team name (`reports` after `platform`). The check of chapter 09 reads the first Goldilocks VPA of the namespace.
- No pod of milestone 3 tolerates the KWOK taint (the check of chapter 12 fails on a stray pod).
- Request budget at rest. Each chapter sets `resources` in its values:

| Chapter | CPU requests added | How |
| :-- | :-- | :-- |
| 13 | 50m, and 25m more when `orphan_team` is set | Kyverno admission controller 25m, reports controller 25m. Background and cleanup controllers off. `orphan` has no request by default. |
| 14 | 0 | Objects only. |
| 15 | 0 | Rules and one dashboard. |
| 16 | 125m | Argo CD application controller, repo server, server and Redis at 25m each. Dex, notifications and ApplicationSet off. `reports` 25m. |
| Sum | 200m | |

### C17. Quotas, budgets and series names

| Team | Requests today (CPU, memory) | Quota `requests.cpu` | Quota `requests.memory` | Cost a month (run rate) | Budget (USD a month) |
| :-- | :-- | :-- | :-- | :-- | :-- |
| checkout | 1800m, 256Mi | 2 | 512Mi | about 181 | 150 |
| search | 1400m, 256Mi | 1500m | 512Mi | about 141 | 160 |
| data | 1000m, 128Mi | 1200m | 256Mi | about 100 | 120 |
| platform | 600m, 128Mi | 800m | 256Mi | about 60, up to 66 with `reports` and `orphan` | 80 |

- The cost column comes from the prices of chapter 04 (100 USD for one vCPU a month, 3.09 USD for one GiB). REC-2063 measures it. Only `checkout` is over its budget, on purpose: one alert fires and three do not.
- Objects: ResourceQuota `team-quota` and LimitRange `team-defaults` in each team namespace. The LimitRange sets only `defaultRequest` (cpu 50m, memory 64Mi).
- Recorded series: `finops:team_cost_usd_month{label_team}` (the expression of the panel "Monthly cost per team" of chapter 05) and `finops:team_budget_usd_month{label_team}` (one rule for each team: `expr: vector(<budget>)` with the label). Alert: `TeamOverBudget`, `finops:team_cost_usd_month > on (label_team) finops:team_budget_usd_month`, `for: 1m`, label `severity: cost`. Dashboard uid: `finops-budgets`.
- The budget numbers are in `15-budgets/prometheus-values.yaml` and nowhere else.

### C18. The GitOps source, and gate G2

- Argo CD reads `https://github.com/aolidev/finops-how-demos.git` (variable `gitops_repo_url`), revision `main` (variable `gitops_revision`), path `kubernetes-tutorial/16-gitops/team`. No credential, no repository Secret, no SSH key.
- The path holds plain manifests. Today: one file `reports.yaml`, a Deployment `reports` in namespace `platform` (`busybox:1.37.0`, `sleep`, labels `app: reports` and `team: platform`, requests cpu 25m and memory 32Mi). REC-2059 makes the file, so it is on the milestone branch from wave 1.
- Argo CD reads only what is pushed. The default `main` works after the merge. Before the merge, a lane and the tester use `-var gitops_revision=k8s-m3/governance`.
- **Gate G2 (operator).** The main session asks the operator to push `k8s-m3/governance` to `origin` after wave 1, and again before wave 7. The repository is public, so the push publishes the branch. If the operator says no, REC-2064 is cancelled.
- A learner who wants to change the request in git uses a fork: `-var gitops_repo_url=https://github.com/<you>/finops-how-demos.git`. The check does not need a fork.

## REC-2059: Root for milestone 3

- **Description.** (1) `variables.tf`: raise the upper bound of `chapter` from 12 to 16 (condition and message). (2) Tutorial `README.md`: rows 13 to 16 with the ideas of the Chapters table; the first paragraph names the third part (chapters 13 to 16: keep the cost low with a policy, a quota, a budget and git); two sentences in "How the chapter variable works": a variable that you leave out goes back to its default, and `export TF_VAR_<name>=<value>` keeps it. (3) `05-grafana.tf`: C14. (4) One line in the Notes of `05-grafana/README.md`: a later chapter adds a dashboard with a `dashboard.json` in its folder. (5) `16-gitops/team/reports.yaml` per C18.
- **Definition of Done.** `terraform fmt -check -recursive` and `terraform validate` pass. `terraform plan -var chapter=17` fails with "chapter must be a whole number from 1 to 16". `grep -cE '^\| 1[3-6] ' README.md` prints 4. `echo 'keys(local.grafana_dashboards)' | terraform console -var chapter=5` prints only `finops-showback`, and with `-var chapter=4` it prints an empty list. On a cluster built with `chapter=5` before the edit, `terraform plan -var chapter=5` after the edit says "No changes", and `./05-grafana/check.sh` exits 0. `kubectl apply --dry-run=server -f 16-gitops/team/reports.yaml` prints `deployment.apps/reports created (server dry run)`. `git diff --name-only` for the ticket lists only the target files.
- **Failing check.** `terraform plan -var chapter=13` fails today: "chapter must be a whole number from 1 to 12".
- **Target files.** `kubernetes-tutorial/variables.tf`, `kubernetes-tutorial/README.md`, `kubernetes-tutorial/05-grafana.tf`, `kubernetes-tutorial/05-grafana/README.md`, `kubernetes-tutorial/16-gitops/team/reports.yaml`.
- **Depends on.** Milestone 2 merged into the base of the branch.
- **Briefs.** `grafana-chart` and `terraform-provider-helm` (both exist: the Grafana brief shows two dashboards under one provider).
- **Owner.** `engineer-infra`. Wave 1. Cluster: yes (chapters 1 to 5).

## REC-2060: AGENTS.md for milestone 3

- **Description.** Four edits. (1) Paths: `.agents/plans/` names `m3-governance.md` with C14 to C18. (2) Commands, last sentence: chapters 07 to 12 add C9 to C13; chapters 13 to 16 add C14 to C18 from `.agents/plans/m3-governance.md`. (3) Rules, the lane line: at most one lane has a cluster at a time; it still sets `TF_VAR_cluster_name` and destroys its cluster when the ticket is done. (4) Rules, one new line: a chapter after 06 puts its rules in `serverFiles."recording_rules.yml"`, because Helm replaces lists (C15). Change nothing else. Traps are not in this ticket: the main session adds them at the end of the milestone.
- **Definition of Done.** `grep -q 'm3-governance.md' AGENTS.md`, `grep -q 'recording_rules.yml' AGENTS.md` and `grep -qi 'one lane' AGENTS.md` pass. `grep -c 'Chapters 07 to 13' AGENTS.md` prints 0. `grep -c '^## ' AGENTS.md` is still 6. `git diff --stat` for the ticket lists only `AGENTS.md`.
- **Failing check.** `grep -q 'm3-governance.md' AGENTS.md` fails today.
- **Target files.** `AGENTS.md`.
- **Depends on.** Nothing.
- **Owner.** `scribe`. Wave 1. Cluster: no.

## REC-2061: Chapter 13 (policy, with Kyverno)

- **Description.** Two releases. `kyverno`: chart `kyverno` 3.10.0 from `https://kyverno.github.io/kyverno/` in namespace `kyverno`; admission controller and reports controller at one replica and a 25m request each; background controller and cleanup controller off (value names from the brief). `policy-objects`: local chart `13-policy/chart` (C9), `depends_on` `kyverno`. It holds two `ValidatingPolicy` objects, `require-team-label` (every Pod has a label `team` that is not empty) and `require-requests` (every container has a CPU request and a memory request), both with `validationActions` from `var.policy_action`, the namespaces of C16, and pod controllers auto-generated. It also holds the namespace `policy-demo` and a Deployment `orphan`: `busybox:1.37.0`, a loop that is busy for 1 second in 40. With `var.orphan_team` empty, `orphan` has no `team` label and no `resources`. With `orphan_team=platform` it has the label and requests of 25m and 32Mi. Variables in `13-policy.tf`: `kyverno_chart_version`; `policy_action` (default `Audit`, validation `Audit` or `Deny`); `orphan_team` (default empty, validation empty or one of the four team names).
  First steps of the ticket, before the README. (a) For each image of the rendered chart, `docker manifest inspect <image>` lists `arm64`. (b) Apply, then measure how long the report for `orphan` takes to appear, and the key that `allocation/compute?window=10m&aggregate=namespace,label:team` returns for `orphan` with and without the label. (c) Set the failure policy of the two policies to `Ignore` if the brief gives the field (open question Q5).
  The chapter teaches three steps, each one apply. Audit: the report lists `orphan`, and its cost is in `__unallocated__` (it is priced on usage, because it has no request). Fix: `-var orphan_team=platform` gives it an owner and a request, the report is clean, and its cost moves to `platform`. Deny: `-var orphan_team=platform -var policy_action=Deny`, and `kubectl run` with no label is refused with the message of the policy. Notes: Deny does not remove a pod that runs; a Deployment with no request is refused before its pod exists; what is left in `__unallocated__` (C16); the order "audit, fix, deny" in production.
- **Definition of Done.** C7 passes for `13-policy`. After `terraform apply -auto-approve -var chapter=13`, `./13-policy/check.sh` exits 0: the admission controller is available; both policies are ready; the policy report shows a `fail` result for `orphan` under each policy; a probe pod with no label (`kubectl -n policy-demo run probe --image=busybox:1.37.0 --dry-run=server`) is accepted; and the OpenCost key from step (b) puts `orphan` under `__unallocated__`. After the apply with `-var orphan_team=platform -var policy_action=Deny`, the same check exits 0: no `fail` result for `orphan`, the probe with no label is refused and the message names `require-team-label`, a probe with the label and requests is accepted, and `orphan` is under `platform`. The check reads the action and the label from the cluster, and takes no argument. In mode Deny, `./02-workloads/check.sh` and `./05-grafana/check.sh` exit 0, and `kubectl -n kube-system run probe --image=busybox:1.37.0 --dry-run=server` is accepted. After `terraform apply -var chapter=12`, `kubectl get validatingwebhookconfigurations,mutatingwebhookconfigurations -o name | grep -c kyverno` prints 0 and `kubectl -n default run probe --image=busybox:1.37.0 --dry-run=server` is accepted. CPU requests rise by at most 50m with the defaults. If the first report takes more than 4 minutes, the check polls up to 10 minutes and the README says so.
- **Failing check.** `./13-policy/check.sh` exits non-zero at `chapter=12` (the resource type `validatingpolicies` is not known).
- **Target files.** `kubernetes-tutorial/13-policy.tf`, `13-policy/values.yaml`, `13-policy/chart/Chart.yaml`, `13-policy/chart/values.yaml`, `13-policy/chart/templates/policies.yaml`, `13-policy/chart/templates/orphan.yaml`, `13-policy/README.md`, `13-policy/check.sh`.
- **Depends on.** REC-2059.
- **Briefs.** `kyverno`, `opencost` (extend).
- **Owner.** `engineer-infra`. Wave 2. Cluster: yes.

## REC-2062: Chapter 14 (quotas)

- **Description.** One release: `team-quotas`, local chart `14-quotas/chart` (C9), `depends_on` `helm_release.teams`. One template makes a `ResourceQuota` `team-quota` for each team in a `range` over the values; one makes a `LimitRange` `team-defaults`. Numbers: C17. The values file holds one row for each team (namespace, CPU, memory), and nothing else. The chapter teaches: a quota on requests is a cost ceiling (quota in vCPU times 100 USD a month); the API server refuses the pod that goes over it, at the door, before any cost; in a namespace with a quota a pod must have a request, so the LimitRange gives a default; a quota that is too tight blocks a rolling update, because the new pod and the old pod count at the same time (Notes, not run); the order of admission (LimitRange default, then the policy of chapter 13, then the quota). The README shows the ceiling in PromQL from `kube_resourcequota` with a `job` filter (Trap 2).
- **Definition of Done.** C7 passes for `14-quotas`. After the apply with `chapter=14`, `./14-quotas/check.sh` exits 0: each of the four namespaces has `team-quota` and `team-defaults`; `checkout` reports 1800m of `requests.cpu` used and 2 hard; a probe pod in `checkout` with the label `team=checkout` and a 500m request (`--dry-run=server`) is refused and the message contains `exceeded quota`; a probe pod in `data` with the label and no `resources` comes back with a 50m CPU request; `kube_resourcequota{type="hard",resource="requests.cpu",namespace="checkout",job="kubernetes-service-endpoints"}` is 2 in Prometheus; and the check prints the ceiling of each team in USD a month. The check passes with `policy_action=Audit` and with `policy_action=Deny`. `./02-workloads/check.sh` still exits 0. The plan from chapter 13 to 14 adds exactly 1 resource. CPU requests on the node do not rise. If the brief shows that a server dry-run does not run the quota, the check makes a real probe pod and deletes it in a `trap`.
- **Failing check.** `./14-quotas/check.sh` exits non-zero at `chapter=13` (ResourceQuota `team-quota` not found in `checkout`).
- **Target files.** `kubernetes-tutorial/14-quotas.tf`, `14-quotas/chart/Chart.yaml`, `14-quotas/chart/values.yaml`, `14-quotas/chart/templates/quota.yaml`, `14-quotas/chart/templates/limitrange.yaml`, `14-quotas/README.md`, `14-quotas/check.sh`.
- **Depends on.** REC-2061 (merged, so the lane builds chapters 1 to 14).
- **Briefs.** `kubernetes-quota`.
- **Owner.** `engineer-infra`. Wave 3. Cluster: yes.

## REC-2063: Chapter 15 (budgets)

- **Description.** No release and no `15-budgets.tf`: the chapter is two values files, as chapter 06 is one. `15-budgets/prometheus-values.yaml` (C3, C15): one rule group `budgets` under `serverFiles."recording_rules.yml"` with the two recorded series and the alert of C17. `15-budgets/dashboard.json` (C14), uid `finops-budgets`: panel 1, cost as a share of budget for each team, red above 100%; panel 2, a table with cost, budget and quota ceiling for each team (`kube_resourcequota` times 100, with a `job` filter). The receiver stays the null receiver of chapter 06. The chapter teaches: a budget is a number that somebody agreed to, kept in a file; the alert compares the run rate with it; a quota stops a pod, a budget only tells a person; the three numbers side by side (cost, budget, ceiling). Notes: "Simulated:" line (the cost is the run rate, cost per hour times 730; production uses the spend of the month so far and a forecast); a warning at 80% is one more rule; why the rules are in `recording_rules.yml` (C15).
- **Definition of Done.** C7 passes for `15-budgets`. After the apply with `chapter=15`, `./15-budgets/check.sh` exits 0 within 5 minutes: the rules API lists `TeamOverBudget` and still lists `IdleCpuShareHigh`; `finops:team_budget_usd_month` has 4 series; `finops:team_cost_usd_month` has 4 series and `checkout` is between 170 and 190; the Alertmanager API has an active `TeamOverBudget` with `label_team="checkout"` and none for the three other teams; Grafana returns the dashboard `finops-budgets`, and the expression of panel 1, run against Prometheus, gives 4 series. `./05-grafana/check.sh` and `./06-alertmanager/check.sh` still exit 0. An apply with `chapter=14` removes the rule and the dashboard. `git diff --name-only` for the ticket lists only the target files. The README gives the measured cost of each team. `grep -qE '^(- )?Simulated:' 15-budgets/README.md` passes.
- **Failing check.** `./15-budgets/check.sh` exits non-zero at `chapter=14` (the rule `TeamOverBudget` is not in the rules API).
- **Target files.** `kubernetes-tutorial/15-budgets/prometheus-values.yaml`, `15-budgets/dashboard.json`, `15-budgets/README.md`, `15-budgets/check.sh`.
- **Depends on.** REC-2059 (C14), REC-2062 (the quota series for panel 2).
- **Briefs.** `prometheus-chart` (extend), `grafana-chart` (extend), `alertmanager` (exists).
- **Owner.** `engineer-infra`. Wave 4. Cluster: yes.

## REC-2064: Chapter 16 (gitops, with Argo CD), behind gate G2

- **Description.** Two releases. `argocd`: chart `argo-cd` 10.20.9 from `https://argoproj.github.io/argo-helm` in namespace `argocd`; Dex, notifications and ApplicationSet off; one replica and a 25m request for each of the four pods that stay; the server on plain HTTP inside the cluster; anonymous read-only access to the page, so no password is typed or stored (value names from the brief; Argo CD makes its own admin Secret in the cluster, and nothing of it is in the repository). `gitops-objects`: local chart `16-gitops/chart` (C9), `depends_on` `argocd`, with one `Application` `platform-reports`: source per C18 from the two variables, destination namespace `platform`, automated sync with prune and self-heal, and the finalizer that removes `reports` when the Application goes. First step: `docker manifest inspect` lists `arm64` for each image of the rendered chart, and `git ls-tree origin/k8s-m3/governance kubernetes-tutorial/16-gitops/team/` lists `reports.yaml` (gate G2 is done). If not, stop and report.
  The chapter teaches: the request of `reports` is one line in git, and that line is a cost decision with an author and a review; Argo CD makes the cluster equal to git; a change by hand (`kubectl set resources`) is drift, Argo CD shows it and puts the old value back; the manifest from git passes the policy of chapter 13 and counts in the quota of chapter 14. Optional step with a fork (C18). Notes: Terraform installs the platform and Argo CD owns one workload here, and production puts the policies, quotas and budget files in git too; Flux does the same work with no page; chapter 16 needs GitHub, as every chapter needs a chart repository.
- **Definition of Done.** C7 passes for `16-gitops`. After `terraform apply -auto-approve -var chapter=16 -var gitops_revision=k8s-m3/governance`, `./16-gitops/check.sh` exits 0 (C10): the Application is `Synced` and `Healthy`; the Deployment `reports` in `platform` is available with a 25m CPU request and the label `team=platform`; the check sets the request to 100m with `kubectl set resources`, the request is 25m again within 5 minutes, and the check prints how long it took. The check passes with `policy_action=Deny`. `./02-workloads/check.sh`, `./09-goldilocks/check.sh` and `./14-quotas/check.sh` still exit 0. After `terraform apply -var chapter=15`, the namespace `argocd` and the Deployment `reports` are gone, with no stuck finalizer. CPU requests rise by at most 125m. `grep -rniE 'password|token|sshPrivateKey' 16-gitops.tf 16-gitops/` finds no value. The ticket does not edit `16-gitops/team/reports.yaml`: a defect in it goes to the main session, because the fix needs a push.
- **Failing check.** `./16-gitops/check.sh` exits non-zero at `chapter=15` (the resource type `applications.argoproj.io` is not known).
- **Target files.** `kubernetes-tutorial/16-gitops.tf`, `16-gitops/values.yaml`, `16-gitops/chart/Chart.yaml`, `16-gitops/chart/values.yaml`, `16-gitops/chart/templates/application.yaml`, `16-gitops/README.md`, `16-gitops/check.sh`.
- **Depends on.** REC-2059 (the manifest), REC-2062 (the quota of `platform`), REC-2063 merged, gate G2.
- **Briefs.** `argo-cd`.
- **Owner.** `engineer-infra`. Wave 5. Cluster: yes.

## REC-2065: Edit the READMEs of milestone 3

- **Description.** Check and fix the chapter READMEs 13 to 16 and the tutorial `README.md` against Skill `my-voice`. Keep every command, number, version and heading. Check that each chapter teaches one idea, that the first line names the chapter before it, that chapter 15 has the "Simulated:" line, and that chapters 13 to 16 use one word for one thing (`Audit` and `Deny` as Kyverno writes them, "quota", "budget", "drift").
- **Definition of Done.** The README part of C7 passes for chapters 13 to 16 (15 if G2 failed). `git diff --stat` for the ticket lists only `README.md` files under `kubernetes-tutorial/`. No line inside a code fence changed.
- **Failing check.** The `my-voice` check of the editor reports findings on the READMEs as the engineers left them. If it reports none, the ticket closes with no change.
- **Target files.** `kubernetes-tutorial/README.md`, `kubernetes-tutorial/1[3-6]-*/README.md`.
- **Depends on.** REC-2059, REC-2061 to REC-2064.
- **Owner.** `editor`. Wave 6. Cluster: no.

## REC-2066: Walk the whole tutorial from zero, chapters 1 to 16

- **Description.** On the merged and pushed milestone branch, with no kind cluster running. Top is 16, or 15 if G2 failed. Every apply from chapter 16 on has `-var gitops_revision=k8s-m3/governance`. (1) Apply chapters 1 to top in order, and run the check of each chapter after its apply. (2) At the top, with `-var fake_nodes=0`: run the checks 01 to 15 again, because milestone 3 must not break an earlier chapter. Record `kubectl describe node` (allocated CPU and memory), `docker stats --no-stream`, and the value of the expression of `IdleCpuShareHigh`. (3) At the top, with `-var fake_nodes=0 -var orphan_team=platform -var policy_action=Deny`: run the checks 02, 05, 10, 11, 13, 14 and 16. Checks 10 and 11 prove that a pod of a namespace that is not governed still starts. (4) Walk down from the top to chapter 12, and check that each step removes only the chapter above. At chapter 12: no Kyverno webhook, and a probe pod is accepted. (5) `terraform destroy`. Follow the How section of each new README by hand once.
- **Definition of Done.** Every check exits 0 in steps 1 to 3. In step 2, CPU requests are at most 6.4 vCPU, `IdleCpuShareHigh` is active, and the node container uses at most 8 GB. `kind get clusters` prints nothing at the end. The report gives the measured numbers and lists every object that a step down left behind (CRDs of Kyverno or Argo CD, if the charts keep them). The main session writes the numbers into the prerequisites of the tutorial `README.md`.
- **Failing check.** The Demo loop of the header fails today (`chapter=13` is refused).
- **Target files.** None. A defect goes back to the ticket of its chapter.
- **Depends on.** REC-2065, and the second push of gate G2.
- **Owner.** `tester`. Wave 7. Cluster: yes.

## Waves

No two tickets in one wave touch the same file. At most one lane has a cluster (C8). The chapter tickets run one after the other, so each lane builds on the merged chapters before it, and the chain is tested at every wave.

| Wave | Tickets | Cluster lanes | Note |
| :-- | :-- | :-- | :-- |
| 1 | REC-2059, REC-2060 | 1 (REC-2059) | Contracts: the bound, the README table, C14, the git manifest, `AGENTS.md`. The docs-scouts write the briefs during this wave (no cluster). After the merge: gate G2, first push. |
| 2 | REC-2061 (13 policy) | 1 | Largest unknown inside the cluster: the report timing and the uninstall. |
| 3 | REC-2062 (14 quotas) | 1 | |
| 4 | REC-2063 (15 budgets) | 1 | |
| 5 | REC-2064 (16 gitops) | 1 | Only if G2 passed. |
| 6 | REC-2065 | 0 | Text only. Then gate G2, second push. |
| 7 | REC-2066 | 1 | Slow suite, full chain 1 to 16. |

## Resource budget (8 vCPU, 12 GB)

- Start: 6.12 vCPU of requests at chapter 12 at rest, from the milestone 2 plan (5.82 measured at chapter 06, plus 300m for chapters 07 to 12). REC-2058 has not measured it yet. The README of chapter 12 measured 5.87 with chapters 01 to 07 and 12, which is 50m under the sum of the plan.
- Milestone 3 adds 200m (C16). Total at rest: 6.32 vCPU.
- The alert of chapter 06 fires while requests are under 6.4 vCPU of 8 (idle share above 20%). Its behaviour:

| State | Requests | Allocatable | Idle share | `IdleCpuShareHigh` |
| :-- | :-- | :-- | :-- | :-- |
| Chapter 16, default (one fake node; the DaemonSet pods on it request about 100m, not measured) | about 6.42 | 12 | about 46% | active |
| Chapter 16, `fake_nodes=0`, at rest | 6.32 | 8 | 21% | active, 80m of room |
| Chapter 16, `fake_nodes=0`, load of chapter 10 on (plus 150m) | 6.47 | 8 | 19% | stops until the load stops. New in milestone 3. |

- So the alert keeps its behaviour at rest. The one change: with no fake node and the HPA load on, it stops for some minutes. The README of chapter 16 says this in one Note. The rule of chapter 06 is not edited.
- A ticket that cannot stay in its budget reports it. The default requests of the two charts are not checked: the briefs give them. Both chapters set `resources` in their values.
- Memory: estimate plus 1.0 GiB of real use (Kyverno two pods about 0.3, Argo CD four pods about 0.7), on top of 1.7 GiB measured at chapter 06 and an estimated 0.8 for milestone 2. About 3.5 GiB of 12. REC-2066 measures it. If the node passes 8 GB, the README of the tutorial says which chapter to stop at on a smaller laptop.
- Real CPU: the teams burn about 2.4 cores. Kyverno and Argo CD are idle most of the time. One cluster at a time keeps the API server fed.

## Risks

- **R1. Kyverno gone, webhook left.** If the webhook configurations stay after the release goes, no pod starts in the cluster. REC-2061 proves the uninstall with a command, and REC-2066 proves it again on the full chain.
- **R2. Kyverno down in mode Deny.** With failure policy `Fail`, a Kyverno pod that is down blocks new pods in every namespace except `kube-system` and `kyverno`. Default of this plan: `Ignore` (Q5). The README names `Fail` and three replicas for production.
- **R3. Report timing.** A report for a workload that exists before the policy comes from the background scan. Its period is not checked. REC-2061 measures first and can raise the poll to 10 minutes.
- **R4. OpenCost and namespace labels.** If OpenCost reads the `team` label of a namespace when the pod has none, a workload with no label in a team namespace is not in `__unallocated__`. This is why `orphan` has its own namespace with no `team` label. REC-2061 measures the key before it writes the check.
- **R5. Server dry-run.** Checks 13 and 14 need admission to run on a dry-run request. The briefs confirm it for Kyverno and for the quota. Fallback in both tickets: a real probe pod, deleted in a `trap`.
- **R6. Chapter 16 needs a pushed branch.** Before the merge, Argo CD reads `k8s-m3/governance` on GitHub. A change to `16-gitops/team/reports.yaml` after wave 1 needs one more push. After the merge the default `main` works, and the branch name is in no committed file.
- **R7. A variable that is left out.** `terraform apply -var chapter=14` with no `-var policy_action=Deny` puts the policy back to `Audit`, and with no `-var fake_nodes=0` it adds the fake node again. REC-2059 documents it. No check depends on a variable that is not a default, except where the ticket says so.
- **R8. Mode Deny and a restart.** In mode Deny with `orphan_team` empty, a pod of `orphan` that stops does not come back. This is the lesson, and it is only in `policy-demo`. The README gives the order: fix, then deny.
- **R9. Quota and a rolling update.** A rollout of `checkout` would need 3600m against a quota of 2. Nothing in the tutorial rolls a team pod. It is a Note in chapter 14, and the check of chapter 16 uses numbers that fit the quota of `platform` (600m, plus 25m, plus 100m, under 800m).
- **R10. The C14 edit.** A change to `05-grafana.tf` can restart Grafana. The key is the dashboard uid, so the rendered values are equal, and REC-2059 proves "No changes" on a running cluster.
- **R11. Images for arm64.** The host is Apple silicon. REC-2061 and REC-2064 start with `docker manifest inspect` for every image, hook images too. An image with no `arm64` build stops the ticket.
- **R12. Chart index.** Kyverno 3.10.0 and Argo CD 10.20.9 are read from the docs page and from `main`, not from the chart index. The briefs confirm both. If a number is wrong, the brief gives the version that ships Kyverno v1.20.x or Argo CD v3.6.x.
- **R13. Milestone 2 is not complete.** Chapters 10 and 11, REC-2057 and REC-2058 are open today. A change in them (names, requests, the README table) can move a line of this plan. The main session reads this plan again before wave 1.

## Needs brief

The main session dispatches one docs-scout for each row before the wave that needs it. Firecrawl allows about 20 requests a minute for all agents together.

| Brief | Pinned version | Needed by | What to fetch |
| :-- | :-- | :-- | :-- |
| `kyverno` | chart `kyverno` 3.10.0 (Kyverno v1.20.0), `https://kyverno.github.io/kyverno/` | REC-2061 | Chart and app version in the index. Values: turn off the background and cleanup controllers, `resources` and replicas for each controller. `ValidatingPolicy` v1: `validationActions`, `matchConstraints.namespaceSelector`, `autogen.podControllers`, the failure policy field, CEL for "label exists and is not empty" and "every container and init container has CPU and memory requests". The ready condition of a policy. Report kind and API group, result fields, background scan period and its flag. Admission on a server dry-run. Uninstall: the webhook clean-up hook and its image, CRDs that stay. `arm64` for every image. |
| `argo-cd` | chart `argo-cd` 10.20.9 (Argo CD v3.6.6), `https://argoproj.github.io/argo-helm` | REC-2064 | Version in the index. Values: Dex, notifications and ApplicationSet off; `resources` for controller, repo server, server and Redis; plain HTTP for the server; anonymous read-only access. `Application`: `source`, `destination`, `syncPolicy.automated` (`prune`, `selfHeal`), the finalizer, `.status.sync.status`, `.status.health.status`. Poll period for git and time to self-heal. A public HTTPS repository with no credential. Service name and port. CRDs on uninstall. `arm64` for every image, Redis too. |
| `kubernetes-quota` | Kubernetes 1.37 docs | REC-2062 | `ResourceQuota` (`requests.cpu`, `requests.memory`, the format of `status.used`), `LimitRange` `defaultRequest`, the order of admission (LimitRanger, validating webhooks, quota), the quota on a server dry-run, the quota and a rolling update, the labels of `kube_resourcequota`. |
| `prometheus-chart` (extend) | chart 30.0.0 | REC-2063 | The default of `serverFiles."recording_rules.yml"`, alert rules in that file, the rule evaluation interval, and the Helm statement that a list in a later values file replaces the earlier list. |
| `grafana-chart` (extend) | chart 15.0.0 | REC-2063 | Whether the Grafana pod restarts or reloads when the dashboards ConfigMap changes, and how long a new dashboard takes to show. |
| `opencost` (extend) | chart 2.5.34 (OpenCost 1.121.4) | REC-2061 | Does `aggregate=label:team` read namespace labels; the key format of `aggregate=namespace,label:team`; the price of a pod with no request. |

No brief needed: `alertmanager`, `terraform-provider-helm`, `kubernetes-service-proxy` (they exist and cover this milestone).

## Not covered

- Kyverno mutate, generate and clean-up policies, `PolicyException`, image verification, and the Kyverno Grafana dashboard.
- A policy for the platform namespaces, and a `team` label for the services of chapters 01 to 12.
- A real receiver for alerts (Slack, email). See Q7.
- Budgets on the spend of the month so far, a forecast, cloud bills, and the budget features of commercial tools.
- LimitRange `max`, limits, quotas on object counts, and quotas across namespaces.
- Flux, ApplicationSet, app-of-apps, a private repository, and the whole platform from git.
- Any change to chapters 01 to 12, except the C14 lines in `05-grafana.tf` and one line in its README. Any change to `container-cost-allocation/`.
- A fix for milestone 2. Traps in `AGENTS.md`.
- Linear tickets, commits, pushes and the pull request: the main session makes them.

## Open questions for the operator

Each question has a default. The plan is built on the defaults.

- **Q1. GitOps tool.** Argo CD or Flux? Default: Argo CD. It is tested on Kubernetes 1.37, and its page shows drift to a reader who is not a platform engineer. Cost: four pods, about 0.7 GiB. Flux is lighter (two controllers) and has no page.
- **Q2. GitOps source.** Argo CD reads the public repository with no credential. Default: yes. It needs the operator to push `k8s-m3/governance` twice before the merge (gate G2). Alternatives: a git server chart inside the cluster (one more service, works offline), or no chapter 16.
- **Q3. One edit to chapter 05.** REC-2059 changes `05-grafana.tf` so that a later chapter can add a dashboard (C14). Default: yes. Without it, chapter 15 has no Grafana panel and the learner reads the budget in Prometheus and Alertmanager.
- **Q4. Policy scope.** The policies govern the four team namespaces and `policy-demo`, not the cluster (C16). Default: accept. The platform services stay in `__unallocated__`, and the README says so.
- **Q5. Kyverno failure policy.** `Ignore` on the laptop, so that a Kyverno pod that is down never blocks the cluster. Default: `Ignore`, with `Fail` named for production.
- **Q6. Budget on the run rate.** Cost per hour times 730, not the spend of the month so far. Default: accept. A cluster that lives one hour has no month.
- **Q7. Receiver.** Question Q4 of milestone 1 is still open. Default: keep the null receiver. No outside service, no secret.
- **Q8. `orphan` and `reports` belong to team `platform`.** A fifth team breaks the check of chapter 05. Default: accept. The cost of `platform` rises by about 5 USD a month, under its budget of 80.
- **Q9. Four new variables.** `policy_action`, `orphan_team`, `gitops_repo_url`, `gitops_revision`. Default: accept. Each one is a step that the learner takes with one apply.
- **Q10. Start.** Cut `k8s-m3/governance` from `k8s-m2/optimization` when REC-2058 is green. Default: yes. Starting before that means two cluster lanes at once.
