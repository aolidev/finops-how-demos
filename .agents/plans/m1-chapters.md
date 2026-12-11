# Milestone m1-chapters: the Kubernetes FinOps tutorial, chapters 01 to 06

Written 2026-12-11 by the architect. Linear milestone: K8S-M1 Tutorial chapters 01-06 in project finops-how-demos (REC-2040 to REC-2048). The main session commits this file on the milestone branch.

## Milestone header

**Working unit.** A new folder `kubernetes-tutorial/`. It is one Terraform root. Each chapter is one `NN-slug.tf` file and one `NN-slug/` folder. The learner moves forward with `terraform apply -var chapter=N`.

**Must land.**

- `AGENTS.md` on the milestone branch, with Tracker, Stack, Paths, Commands, Rules and Traps.
- Chapters 01 to 06 (basics and observability). Each chapter applies, has a check script that passes, and has a README with the learning notes.
- The published lab `container-cost-allocation/` has no change: `git diff --stat main -- container-cost-allocation/` prints nothing.

**Demo.** From `kubernetes-tutorial/`, on a laptop with Docker (8 CPUs, 12 GB):

```bash
terraform init
for n in 1 2 3 4 5 6; do
  terraform apply -auto-approve -var chapter=$n
  ./0$n-*/check.sh
done
terraform destroy -auto-approve
```

Each `check.sh` exits 0. Each apply adds only the resources of that chapter.

**Design.** See "Layout decision" and "Shared contracts" below.

## The full arc (three milestones)

Only milestone 1 has tickets. Milestones 2 and 3 are chapter titles. Each one gets its own plan after its docs briefs exist.

| No | Chapter | One idea | Milestone |
| :-- | :-- | :-- | :-- |
| 01 | cluster | A cluster is capacity that you pay for. Terraform creates a kind cluster. | 1 |
| 02 | workloads | A request reserves capacity. A label names the owner. | 1 |
| 03 | prometheus | Usage and requests are time series. Compare them with PromQL. | 1 |
| 04 | opencost | Cost is price times the greater of request and usage. Idle is capacity that nobody requested. | 1 |
| 05 | grafana | A dashboard shows cost per team to the people who pay. | 1 |
| 06 | alertmanager | An alert turns a cost number into an action. | 1 |
| 07 | metrics-server | The resource metrics API: `kubectl top`. HPA and VPA need it. | 2 |
| 08 | vpa | VPA recommends a request from real usage (recommend mode first). | 2 |
| 09 | goldilocks | One page with a VPA recommendation for each workload. | 2 |
| 10 | hpa | Scale replicas with load. | 2 |
| 11 | keda | Scale on events and to zero. | 2 |
| 12 | nodes | Remove a node, and the cost goes down. Simulated: see risk R8. | 2 |
| 13 | policy | Kyverno refuses a workload that has no `team` label. | 3 |
| 14 | quotas | ResourceQuota and LimitRange set a limit for each team. | 3 |
| 15 | budgets | A budget for each team as an alert rule on OpenCost metrics. | 3 |
| 16 | gitops | Argo CD or Flux applies the platform from git. | 3 |

Chapter numbers continue across milestones. The chapters of milestones 2 and 3 can change when their plans are written.

## Layout decision

**Decision: one Terraform root, one number variable `chapter`, one file and one folder per chapter.**

| Option | Result |
| :-- | :-- |
| One self-contained folder per chapter | Refused. Chapter 6 would copy chapters 1 to 5. The learner cannot see the diff of a chapter. A fix must be made in 6 places. Each chapter builds a new cluster (2 minutes, and OpenCost needs 15 minutes of data again). |
| Git tags | Refused. A fix to chapter 2 means that every later tag moves. The learner must check out a tag for each step. |
| One root with `-var chapter=N` | Chosen. The cluster and its data stay. `terraform plan` shows exactly the resources of the new chapter, which is the diff the learner reads. A lower number removes the later chapters. |

**The existing lab: leave it alone, live beside it, reuse two files read-only.**

- `container-cost-allocation/` is linked from a published guide. No ticket writes to it.
- The tutorial does not wrap the lab root. The lab installs everything in one apply, and the tutorial must add one service per chapter.
- Chapter 02 installs the chart `container-cost-allocation/charts/teams` by its relative path. Chapter 04 documents `container-cost-allocation/scripts/costs.sh` (it reads `API` from the environment). Reason: the same four teams and the same numbers as the guide, and no copy to keep in step.
- The tutorial cluster has its own name (`finops-tutorial`), so it does not collide with the lab cluster `finops-lab`.

**Chart choice.** Chapter 03 uses the plain `prometheus-community/prometheus` chart at 30.0.0, the same as the lab (verified today). It does not use `kube-prometheus-stack`: that chart installs Prometheus, Grafana, Alertmanager and an operator in one step, which hides the "one service per chapter" idea and needs more memory. The README of chapter 03 says in one sentence that production clusters often run `kube-prometheus-stack`.

## Shared contracts

All paths are relative to `kubernetes-tutorial/` unless they start with the repository root.

### C1. Files of the root (REC-2041 owns them)

| File | Content |
| :-- | :-- |
| `versions.tf` | Same constraints as the lab: Terraform `>= 1.6`, `tehcyx/kind ~> 0.13`, `hashicorp/helm ~> 3.3`. |
| `.terraform.lock.hcl` | Committed. It pins the exact provider versions. |
| `variables.tf` | `chapter` (number, default `1`), `cluster_name` (default `finops-tutorial`), `kubernetes_version` (default `v1.37.0`). Nothing else. |
| `01-cluster.tf` | `kind_cluster.lab`, `locals.cluster`, `provider "helm"`. Same shape as `container-cost-allocation/terraform/main.tf` lines 4 to 21. No `count`: the cluster is always there. |
| `outputs.tf` | `kubeconfig_path`. |
| `README.md` | The tutorial index: prerequisites, how the `chapter` variable works, the table of the six chapters with links, clean-up. |

### C2. Files of a chapter (the chapter ticket owns them)

```text
NN-slug.tf                  resources of the chapter, and its own chart-version variable (none if the chapter adds only values)
NN-slug/README.md           the learning notes (contract C5)
NN-slug/check.sh            exit 0 when the chapter works (contract C4)
NN-slug/values.yaml         values of the chapter's own chart, if it installs one
NN-slug/prometheus-values.yaml   optional: settings that this chapter adds to Prometheus (contract C3)
```

Rules:

1. Every resource of chapter N has `count = var.chapter >= N ? 1 : 0`.
2. A chapter declares its chart version as a `variable` with a pinned default in its own `NN-slug.tf`. It does not edit `variables.tf`.
3. A chapter never edits a file of an earlier chapter. C3 is the only way to change an earlier service.
4. Only the `helm` provider. A raw manifest goes through chart values. A new provider is a new dependency: stop and ask the operator.
5. Folder names: `01-cluster`, `02-workloads`, `03-prometheus`, `04-opencost`, `05-grafana`, `06-alertmanager`.
6. Namespaces and release names match the lab where the service is the same: `prometheus` in `prometheus-system`, `opencost` in `opencost`. New: `grafana` in `grafana`. Alertmanager is part of the `prometheus` release.

### C3. Prometheus values from later chapters

`03-prometheus.tf` builds the values of the Prometheus release from every chapter at or below `var.chapter`:

```hcl
locals {
  # A chapter adds Prometheus settings in <NN-slug>/prometheus-values.yaml.
  # Files load in chapter order, up to var.chapter. A later file wins.
  prometheus_values = [
    for f in fileset(path.module, "[0-9][0-9]-*/prometheus-values.yaml") :
    file("${path.module}/${f}") if parseint(substr(f, 0, 2), 10) <= var.chapter
  ]
}
```

`helm_release.prometheus` sets `values = local.prometheus_values`. The values of chapter 03 itself are in `03-prometheus/prometheus-values.yaml`.

Checked today in a throwaway folder with Terraform 1.17.1: `terraform validate` passes, and `-var chapter=4` loads the files of chapters 03 and 04 and skips 06. `fileset` returns a sorted set, so the order is the chapter order.

Why this line, which a reader must decode once: chapter 04 adds a scrape job and chapter 06 turns on Alertmanager and adds a rule. Without it, both tickets edit `03-prometheus.tf`, and the diff of a chapter spreads over earlier files. The README of chapter 03 explains the line in its Notes.

### C4. `check.sh`

- Bash, `set -euo pipefail`, passes `shellcheck`. Runs from `kubernetes-tutorial/`: `./NN-slug/check.sh`.
- First line of work: `export KUBECONFIG="${KUBECONFIG:-$(terraform output -raw kubeconfig_path)}"`.
- Second line: `[ -f "$KUBECONFIG" ] || { echo "fail: no kubeconfig, run terraform apply first" >&2; exit 1; }`. Without it, a failed `terraform output` leaves KUBECONFIG empty and kubectl falls back to `~/.kube/config`, another cluster (found in REC-2041).
- It needs no port-forward. It reads services through the API server proxy: `kubectl get --raw "/api/v1/namespaces/<ns>/services/<service>:<port>/proxy/<path>"`.
- Metrics arrive late. A check polls (10 seconds, up to 5 minutes), then fails with one line that says what is missing.
- It asserts only facts that are true within 5 minutes. Idle cost needs about 15 minutes to settle, so no check asserts an idle number.
- No shared helper file. The two setup lines repeat in each script.

### C5. Chapter `README.md`

Exact headings, in this order. Limit: 150 lines.

```text
# Chapter NN: <title>
(one line: what you need before, and what you can do after)
## Why        the problem, in two to four sentences
## What       what this chapter adds: a small tree or table, and the files of the chapter
## How        numbered steps, one command per step, each with "You should see"
## Look for   what to read in kubectl, Prometheus, and (from chapter 04) OpenCost
## Notes      the learning notes: terms, traps, and what production does differently
## Versions   chart and app versions of this chapter
## Sources    official docs only, with URLs
```

- Step 1 of How is always `terraform apply -var chapter=N`. The step after the apply is `./NN-slug/check.sh`.
- The text follows Skill `my-voice`.

### C6. Local ports for port-forward (so chapters do not clash)

| Service | Local port |
| :-- | :-- |
| OpenCost API | 9003 |
| OpenCost UI | 9090 |
| Prometheus | 9091 |
| Alertmanager | 9093 |
| Grafana | 3000 |

### C7. Checks that every chapter ticket runs (from `kubernetes-tutorial/`)

```bash
terraform fmt -check -recursive
terraform validate
shellcheck NN-slug/check.sh
for h in Why What How "Look for" Notes Versions Sources; do grep -q "^## $h" NN-slug/README.md || echo "missing: $h"; done
test "$(wc -l < NN-slug/README.md)" -le 150
git diff --stat main -- ../container-cost-allocation/      # prints nothing
```

### C8. One cluster name per lane

A kind cluster name is global in Docker. A lane that works at the same time as another lane sets `TF_VAR_cluster_name=finops-t<ticket number>` in its worktree. A lane destroys its cluster when its ticket is done. The lab cluster `finops-lab` runs on this laptop today: the operator destroys it before wave 2 (risk R1).

## REC-2040: AGENTS.md and the root README row

- **Description.** Write `AGENTS.md` at the repository root. Start from the Tracker section on `origin/docs/REC-1955-tracker-project` and keep it word for word. Add Stack (Terraform 1.17.1 tested, providers and versions from C1, kind node v1.37.0, Docker with 8 CPUs and 12 GB, Helm charts through the Terraform `helm` provider, bash, kubectl, jq, curl, shellcheck), Paths (`container-cost-allocation/` is a published lab and is frozen; `kubernetes-tutorial/` with contract C2; `.agents/plans/`, `.agents/briefs/`), Commands (C7, the apply of a chapter, the check, destroy), Rules (C2 rules 3 and 4, C8, no cloud account, every chart version pinned, never commit state or kubeconfig), and Traps (the five lessons below). Add one row for the tutorial to the table in the root `README.md`, and change "Each folder is one lab" so that it is true for the tutorial too.
- **Traps to record.** (1) `kube_pod_labels` comes from the `opencost` scrape job; kube-state-metrics does not export pod labels by default. (2) `kube_pod_container_resource_requests` comes from kube-state-metrics and from OpenCost: a PromQL query must filter on `job`, or it counts twice. (3) Idle cost needs about 15 minutes to settle. (4) The cluster has no metrics-server before chapter 07, so `kubectl top`, HPA and VPA do not work. (5) metrics-server on kind needs `--kubelet-insecure-tls`; VPA 1.8.x supports Kubernetes 1.36 to 1.38.
- **Definition of Done.** `grep -c '^## ' AGENTS.md` is 6 or more, and `grep -q '^## Tracker' AGENTS.md` passes. `git diff origin/docs/REC-1955-tracker-project -- AGENTS.md` shows no removed line. `grep -q 'kubernetes-tutorial' README.md` passes. Every path named in `AGENTS.md` exists at the end of the milestone.
- **Failing check.** `test -f AGENTS.md && grep -q '^## Commands' AGENTS.md` fails on `main` today.
- **Target files.** `AGENTS.md`, `README.md` (repository root).
- **Depends on.** Nothing. The main session makes the Tracker commit reachable from the milestone branch (open question Q2).
- **Owner.** `scribe`.

## REC-2041: Root scaffold and chapter 01 (cluster)

- **Description.** Create the root files of C1 and chapter 01. The cluster is the lab cluster with a new default name. Chapter 01 teaches: the node is a Docker container, its allocatable CPU is the capacity that you pay for, and Terraform creates and removes it. The tutorial `README.md` lists all six chapters (the links resolve when wave 4 lands).
- **Definition of Done.** C7 passes for `01-cluster`. `terraform apply -auto-approve` (default `chapter=1`) ends with `Resources: 1 added`. `./01-cluster/check.sh` exits 0: one node is `Ready`, and its allocatable CPU is 8. `.terraform.lock.hcl` is committed. `git status --short` shows no state file and no kubeconfig (the root `.gitignore` already covers `*.tfstate` and `*-config`).
- **Failing check.** `./01-cluster/check.sh` exits non-zero before the apply (no cluster, so `terraform output` fails).
- **Target files.** `kubernetes-tutorial/versions.tf`, `variables.tf`, `outputs.tf`, `01-cluster.tf`, `.terraform.lock.hcl`, `README.md`, `01-cluster/README.md`, `01-cluster/check.sh`.
- **Depends on.** Nothing.
- **Briefs.** `terraform-provider-kind`, `terraform-provider-helm` (provider block only).
- **Owner.** `engineer-infra`.

## REC-2042: Chapter 02 (workloads)

- **Description.** One `helm_release` of the local chart `${path.module}/../container-cost-allocation/charts/teams`, with `count` for chapter 2. The chapter teaches requests and labels with `kubectl` only: `kubectl get pods -A -L team` and the "Allocated resources" part of `kubectl describe node`. No cost yet.
- **Definition of Done.** C7 passes for `02-workloads`. After `terraform apply -auto-approve -var chapter=2`, `./02-workloads/check.sh` exits 0: the four Deployments `checkout`, `search`, `data`, `platform` are available, each pod has a `team` label, and the CPU requests of the four pods sum to 4800m. The plan from chapter 1 to chapter 2 adds exactly 1 resource.
- **Failing check.** `./02-workloads/check.sh` exits non-zero at `chapter=1` (namespace `checkout` not found).
- **Target files.** `kubernetes-tutorial/02-workloads.tf`, `02-workloads/README.md`, `02-workloads/check.sh`.
- **Depends on.** REC-2041.
- **Briefs.** `terraform-provider-helm` (local chart path).
- **Owner.** `engineer-infra`.

## REC-2043: Chapter 03 (prometheus)

- **Description.** Install the `prometheus` chart 30.0.0 in `prometheus-system` with contract C3. Keep Pushgateway and Alertmanager off, as in the lab. The chapter teaches: a metric is a time series, kube-state-metrics gives the requests, cAdvisor gives the usage, and one PromQL query compares them for each namespace. The Notes explain the C3 line and name `kube-prometheus-stack`.
- **Definition of Done.** C7 passes for `03-prometheus`. After the apply with `chapter=3`, `./03-prometheus/check.sh` exits 0: the Prometheus query API answers through the API server proxy, `up{job="kubernetes-nodes-cadvisor"}` is 1, and `kube_pod_container_resource_requests` returns at least one series. The exact job names come from the brief, not from memory. The README shows the two queries (requests and usage per namespace) with a `job` filter that is still correct after chapter 04.
- **Failing check.** `./03-prometheus/check.sh` exits non-zero at `chapter=2` (service `prometheus-server` not found).
- **Target files.** `kubernetes-tutorial/03-prometheus.tf`, `03-prometheus/prometheus-values.yaml`, `03-prometheus/README.md`, `03-prometheus/check.sh`.
- **Depends on.** REC-2041. Not REC-2042: the check needs no team workload.
- **Briefs.** `prometheus-chart`, `kubernetes-service-proxy`.
- **Owner.** `engineer-infra`.

## REC-2044: Chapter 04 (opencost)

- **Description.** Install the `opencost` chart 2.5.34 in `opencost`, with the lab price (0.136986 USD per vCPU-hour, which is 100 USD per vCPU per month). Add the `opencost` scrape job to Prometheus through `04-opencost/prometheus-values.yaml` (C3). The chapter teaches: cost is price times the greater of request and usage, `__idle__`, `__unallocated__`, and allocation by the `team` label. The learner sees Terraform change the Prometheus release in place: that is the scrape job. The How section runs `../container-cost-allocation/scripts/costs.sh` after a port-forward on 9003.
- **Definition of Done.** C7 passes for `04-opencost`. After the apply with `chapter=4`, `./04-opencost/check.sh` exits 0: the allocation API (through the proxy, `aggregate=label:team`) returns `checkout` with a CPU request average between 1.7 and 1.9; CPU cost divided by CPU core-hours is 0.137 within 1%; and Prometheus has `kube_pod_labels{job="opencost"}`. The ticket does not edit `03-prometheus.tf`: `git diff --name-only` for the ticket lists only the target files. The Notes hold traps 1 to 3 from REC-2040.
- **Failing check.** `./04-opencost/check.sh` exits non-zero at `chapter=3` (service `opencost` not found).
- **Target files.** `kubernetes-tutorial/04-opencost.tf`, `04-opencost/values.yaml`, `04-opencost/prometheus-values.yaml`, `04-opencost/README.md`, `04-opencost/check.sh`.
- **Depends on.** REC-2042, REC-2043.
- **Briefs.** `opencost` (chart values, allocation API, exported metrics), `prometheus-chart` (`extraScrapeConfigs`).
- **Owner.** `engineer-infra`.

## REC-2045: Chapter 05 (grafana)

- **Description.** Install the Grafana chart from `https://grafana-community.github.io/helm-charts` (repository checked today; the brief gives the version to pin) in `grafana`. Set the Prometheus datasource and one dashboard through chart values: monthly cost per team, request against usage per team, and the idle share. Every query filters on `job` (trap 2). No password in the repository: the brief gives the supported way (anonymous viewer, or the secret that the chart generates). The chapter teaches showback: the same numbers as `costs.sh`, on a page a team can open.
- **Definition of Done.** C7 passes for `05-grafana`. After the apply with `chapter=5`, `./05-grafana/check.sh` exits 0: `/api/health` answers `ok` through the proxy, the Prometheus datasource exists, and the dashboard is found by its uid. The check also runs the "cost per team" query of the dashboard against Prometheus and gets four series, with `checkout` between 170 and 190 USD per month. `grep -ri password 05-grafana*` finds no value.
- **Failing check.** `./05-grafana/check.sh` exits non-zero at `chapter=4` (namespace `grafana` not found).
- **Target files.** `kubernetes-tutorial/05-grafana.tf`, `05-grafana/values.yaml`, `05-grafana/dashboard.json`, `05-grafana/README.md`, `05-grafana/check.sh`.
- **Depends on.** REC-2044.
- **Briefs.** `grafana-chart`, `opencost` (metric names).
- **Owner.** `engineer-infra`.

## REC-2046: Chapter 06 (alertmanager)

- **Description.** Turn on the Alertmanager of the `prometheus` chart and add one alert rule, both through `06-alertmanager/prometheus-values.yaml` (C3). The rule: the idle CPU share of the cluster (1 minus requests over allocatable) is above a threshold that the tutorial cluster crosses (about 27% is idle with the four teams). The receiver is a null receiver: no outside service, no secret. The learner reads the alert in the Alertmanager page on port 9093. If the values file is enough, the chapter has no `06-alertmanager.tf`, and the README says that this chapter is one values file.
- **Definition of Done.** C7 passes for `06-alertmanager`. After the apply with `chapter=6`, `./06-alertmanager/check.sh` exits 0: the Prometheus rules API lists the rule, and within 5 minutes the Alertmanager API (`/api/v2/alerts`, through the proxy) returns the alert as active. An apply with `chapter=5` removes the Alertmanager pod and the rule.
- **Failing check.** `./06-alertmanager/check.sh` exits non-zero at `chapter=5` (the rule is not in the rules API).
- **Target files.** `kubernetes-tutorial/06-alertmanager.tf` (only if needed), `06-alertmanager/prometheus-values.yaml`, `06-alertmanager/README.md`, `06-alertmanager/check.sh`.
- **Depends on.** REC-2044.
- **Briefs.** `prometheus-chart` (`alertmanager.*`, `serverFiles`), `alertmanager` (config, API v2).
- **Owner.** `engineer-infra`.

## REC-2047: Edit the seven READMEs

- **Description.** Check and fix `kubernetes-tutorial/README.md` and the six chapter READMEs against Skill `my-voice`. Keep every command, number, version and heading. Check that each chapter teaches one idea and that the first line names the chapter before it.
- **Definition of Done.** The README part of C7 passes for all six chapters. `git diff --stat` for the ticket lists only `README.md` files under `kubernetes-tutorial/`. No fenced code block changed: `git diff` for the ticket shows no changed line inside a code fence.
- **Failing check.** The `my-voice` check of the editor reports findings on the READMEs as the engineers left them. If it reports none, the ticket closes with no change.
- **Target files.** `kubernetes-tutorial/README.md`, `kubernetes-tutorial/0[1-6]-*/README.md`.
- **Depends on.** REC-2041 to REC-2046.
- **Owner.** `editor`.

## REC-2048: Walk the whole tutorial from zero

- **Description.** On the merged milestone branch, with no kind cluster running: run the Demo loop from the header, then walk down (`chapter=5` to `chapter=1`) and check that each step removes only that chapter, then `terraform destroy`. Follow the How section of each README by hand once, command by command. At `chapter=6`, record `kubectl describe node` (allocated CPU and memory) and `docker stats --no-stream`.
- **Definition of Done.** All six checks exit 0 on the way up. Each step down destroys only the resources of the chapter above. Allocated CPU requests at `chapter=6` are at most 7 vCPU, and the node container uses at most 6 GB. `kind get clusters` prints nothing at the end. The report gives the two measured numbers, and the main session writes them into the tutorial `README.md` prerequisites.
- **Failing check.** The Demo loop fails on `main` today (`kubernetes-tutorial/` does not exist).
- **Target files.** None. A defect in a check script goes back to the chapter's ticket.
- **Depends on.** REC-2047.
- **Owner.** `tester`.

## Waves

No two tickets in one wave touch the same file. Chapters depend on each other, so the waves follow the chain.

| Wave | Tickets | Note |
| :-- | :-- | :-- |
| 1 | REC-2040, REC-2041 | Contracts: `AGENTS.md` and the root. |
| 2 | REC-2042, REC-2043 | Two lanes, two cluster names (C8). |
| 3 | REC-2044 | Needs the teams and Prometheus. |
| 4 | REC-2045, REC-2046 | Two lanes, two cluster names (C8). Each lane runs the full chapter 04 stack: see risk R1. |
| 5 | REC-2047 | Text only. |
| 6 | REC-2048 | Slow suite, one cluster. |

## Resource budget (8 vCPU, 12 GB)

- Measured today on the lab (the same stack as chapter 04): pods request about 5.8 of 8 vCPU. The teams request 4.8, `kube-system` 0.95.
- Chapters 05 and 06 add Grafana and Alertmanager. Estimate: under 0.3 vCPU of requests and under 0.5 GB. REC-2048 measures it.
- Milestone 1 fits on one cluster. Two clusters at once (waves 2 and 4) fit only when the lab cluster is gone.
- Milestone 2: HPA and KEDA need free CPU to scale into, and the four teams leave about 2 vCPU. Its plan must use small requests for the scaled workload, or lower the team requests in that chapter.
- Milestone 3: Kyverno and Argo CD together add several controllers and an estimated 2 to 3 GB. All 16 chapters at once may not fit in 12 GB. Its plan must measure first and, if needed, let the learner turn off a heavy earlier chapter.

## Risks

- **R1. Clusters at the same time.** `finops-lab` is running on this laptop now. Three clusters do not fit. The operator destroys the lab cluster before wave 2. If wave 4 is slow or a check is unstable under CPU pressure, run REC-2045 and REC-2046 one after the other.
- **R2. The tutorial reads two lab files.** A change to `charts/teams` or `costs.sh` changes chapters 02 and 04. The lab is frozen, so the risk is low. If the lab must change later, copy the chart into `02-workloads/` in that ticket.
- **R3. The C3 line.** It is one clever line. It is checked on Terraform 1.17.1. The floor in `versions.tf` is 1.6: REC-2043 confirms `parseint` and `fileset` on the floor version from the Terraform docs, or raises the floor.
- **R4. `count` and going back.** A lower `chapter` removes releases. Prometheus data goes away only at `chapter` 2 or lower. The tutorial README says so.
- **R5. Late metrics.** A check that asserts too early is flaky. C4 sets the poll and forbids idle numbers.
- **R6. Grafana chart home.** The chart lives in `grafana-community/helm-charts` (checked today). The version is not pinned until the brief exists.
- **R7. Job names.** The job labels of the `prometheus` chart (`kubernetes-nodes-cadvisor`, `kubernetes-service-endpoints`) are from today's run, not from the docs. The brief confirms them.
- **R8. Node autoscaling on kind (milestone 2, chapter 12).** Checked today in the official repositories. Karpenter has a KWOK provider (`kubernetes-sigs/karpenter`, `kwok/README.md`), and it works with kind, but the install is `make install-kwok` and `make apply` from a clone, with an image built by `ko`. There is no published chart or image in that README, so it does not fit a `helm_release` and it adds Go and `ko` as tools. The Cluster Autoscaler KWOK provider README (`cluster-autoscaler/cloudprovider/kwok/README.md`) returns 404 on `master` today, and issue 10105 reports broken cloud-provider links: its state is not verified. KWOK itself installs in a cluster with a Helm chart (`kwok.sigs.k8s.io/docs/user/kwok-in-cluster/`). So chapter 12 is not committed. Its plan needs a brief first. The fallback is KWOK alone: fake nodes that the learner adds and removes by hand, with a clear note that no autoscaler runs. Whether OpenCost prices a fake node is also not verified.
- **R9. One provider.** The plan uses only the `helm` provider. A ticket that needs the `kubernetes` provider stops and asks.

## Needs brief

No brief exists yet (`.agents/briefs/` is not there). The main session dispatches a docs-scout for each line before the wave that needs it.

| Brief | Pinned version | Needed by | What to fetch |
| :-- | :-- | :-- | :-- |
| `terraform-provider-kind` | `tehcyx/kind` 0.13.0 | REC-2041 | `kind_cluster` arguments and outputs. |
| `terraform-provider-helm` | `hashicorp/helm` 3.3.0 | REC-2041 to REC-2046 | `helm_release`: `values`, `set` as a list, local chart path, `count`. |
| `prometheus-chart` | `prometheus-community/prometheus` 30.0.0 (Prometheus v3.16.0) | REC-2043, REC-2044, REC-2046 | Default scrape job names, `extraScrapeConfigs`, `alertmanager.*`, `serverFiles` for rules, service names and ports. |
| `opencost` | chart 2.5.34 (OpenCost 1.121.4) | REC-2044, REC-2045 | Chart values (`customPricing`, Prometheus address), allocation API parameters and fields, exported metric names. |
| `grafana-chart` | latest stable from `grafana-community/helm-charts` | REC-2045 | Datasource and dashboard values, anonymous access, service name and port. |
| `alertmanager` | the version inside `prometheus` chart 30.0.0 | REC-2046 | Config with a null receiver, API v2 alerts path. |
| `kubernetes-service-proxy` | Kubernetes 1.37 | REC-2043 to REC-2046 | The API server proxy path for a service, with a port. |

For the plans of milestones 2 and 3 (not for this milestone): metrics-server, VPA 1.8.x, Goldilocks, KEDA, KWOK, Cluster Autoscaler KWOK provider, Karpenter KWOK provider, Kyverno, Argo CD or Flux.

## Not covered

- Chapters 07 to 16. They are titles only.
- Logs and traces (Loki, Tempo, OpenTelemetry). They are common in production, but they add no cost signal to the tutorial and they use memory. See open question Q3.
- `kube-prometheus-stack` and the Prometheus operator.
- Any change to `container-cost-allocation/` or to the guide on finops.how.
- A CI workflow for `fmt` and `validate`.
- Cloud prices, more than one node, Windows-specific steps.
- Linear tickets and the branch: the main session creates them.

## Open questions for the operator

- **Q1.** Folder name `kubernetes-tutorial/`: keep it, or another name?
- **Q2.** `AGENTS.md`: start the milestone branch from `origin/docs/REC-1955-tracker-project`, or merge that branch to `main` first?
- **Q3.** Is a logs chapter (Loki) wanted in milestone 1? The plan leaves it out.
- **Q4.** Chapter 06 uses a null receiver. Is a real receiver (Slack or email) wanted later, in chapter 15?
- **Q5.** The lab cluster `finops-lab` is running. May it be destroyed before wave 2?
- **Q6.** Metrics-server is chapter 07 (milestone 2), as in the ask. Moving it to milestone 1 would give `kubectl top` in chapter 02. Keep the order of the ask?
