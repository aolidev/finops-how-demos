# Milestone m2-optimization: the Kubernetes FinOps tutorial, chapters 07 to 13

Written 2026-12-11 by the architect. Branch `k8s-m2/optimization`. Linear milestone: K8S-M2 (the main session creates it and gives each ticket REC-2049 to REC-2058 its REC number). The main session commits this file on the milestone branch.

Milestone 1 is merged. Its plan `.agents/plans/m1-chapters.md` still holds: contracts C1 to C8 apply to every ticket here. This plan adds C9 to C13 and changes two lines of C2, C4 and C6.

## Milestone header

**Working unit.** The Terraform root `kubernetes-tutorial/`. Each new chapter is one `NN-slug.tf` file and one `NN-slug/` folder, as in milestone 1.

**Must land.**

- Chapters 07 to 12. Each chapter applies with `-var chapter=N`, has a check that exits 0, and has a README (C5).
- Chapter 13 lands only if gate G1 passes (see REC-2056). If the gate fails, the milestone is complete with chapter 12.
- `AGENTS.md` has a correct Trap 3 and names this plan.
- The published lab has no change: `git diff --stat main -- container-cost-allocation/` prints nothing.
- No new Terraform provider: `git diff --stat main -- kubernetes-tutorial/versions.tf kubernetes-tutorial/.terraform.lock.hcl` prints nothing.

**Demo.** From `kubernetes-tutorial/`, with chapters 01 to 06 applied:

```bash
for n in 07 08 09 10 11 12; do
  terraform apply -auto-approve -var chapter=${n#0}
  ./$n-*/check.sh
done
terraform apply -auto-approve -var chapter=12 -var fake_nodes=0   # the node goes, and its cost goes
terraform destroy -auto-approve
```

**Design.** Every service is a pinned Helm chart in a `helm_release`. An object that no upstream chart makes (a VPA object, an HPA, a ScaledObject, a Node) is in a small local chart in the chapter folder (C9). Scaling needs load: each scaling chapter has its own small demo workload, and its check turns the load on and off (C10, C11). The four teams of chapter 02 are never changed.

## Chapters

| No | Folder | One idea | Service (chart, version) | Simulated |
| :-- | :-- | :-- | :-- | :-- |
| 07 | `07-metrics-server` | The resource metrics API gives usage now. `kubectl top`, HPA and VPA read it. | `metrics-server` 3.14.0 (app 0.9.0) | Nothing. |
| 08 | `08-vpa` | VPA recommends a request from real usage. The gap between request and recommendation is money. | `vertical-pod-autoscaler` 0.18.0 (VPA 1.8.1), recommender only | Nothing. |
| 09 | `09-goldilocks` | One page with a recommendation for every workload. | `goldilocks` 11.3.2 | Nothing. |
| 10 | `10-hpa` | HPA adds replicas when usage is above a share of the request. | HPA is part of Kubernetes. Local chart only. | The load (a loop of HTTP calls). |
| 11 | `11-keda` | KEDA scales on a number from outside the pod, and down to zero. Zero replicas cost zero. | `keda` 2.21.1 | The queue (see C11). |
| 12 | `12-nodes` | A node is the unit that you pay for. Add one and the idle cost goes up. Remove it and the cost goes down. | `kwok` 0.3.0 and `stage-fast` 0.3.0 (KWOK v0.8.0) | The node. No autoscaler runs. |
| 13 | `13-cluster-autoscaler` | Cluster Autoscaler adds a node for pods that do not fit and removes a node that nobody needs. Gate G1. | `cluster-autoscaler` chart, KWOK provider (version from the brief) | The nodes and the pods on them. The autoscaler is real. |

Order: as in the milestone 1 plan. One change: chapter 13 is new. Reason: the operator wants to try the services that remove nodes, and one chapter keeps one idea (12: a node costs money; 13: a controller manages nodes). If chapter 13 lands, the chapters of milestone 3 move by one (policy becomes 14).

## Facts checked today (Firecrawl, official repositories)

| Fact | Source |
| :-- | :-- |
| metrics-server chart 3.14.0, app 0.9.0. Repository `https://kubernetes-sigs.github.io/metrics-server/`. | `kubernetes-sigs/metrics-server`, `charts/metrics-server/Chart.yaml` on `master` |
| An official VPA chart exists: `vertical-pod-autoscaler` 0.18.0, app 1.8.1, repository `https://kubernetes.github.io/autoscaler`. Its README says "under development and is not ready for production use". CRDs are chart templates with `helm.sh/resource-policy: keep` (`crds.keep`). | `kubernetes/autoscaler`, `vertical-pod-autoscaler/charts/vertical-pod-autoscaler/` on `master` |
| The Fairwinds `vpa` chart 5.2.1 ships VPA 1.7.1. It is not used: VPA 1.8.x is the line for Kubernetes 1.36 to 1.38. | `FairwindsOps/charts`, `stable/vpa/Chart.yaml` |
| Goldilocks chart 11.3.2, app v4.16.3, repository `https://charts.fairwinds.com/stable`. `vpa.enabled` and `metrics-server.enabled` are false by default. `controller.flags` takes `on-by-default: true`. `dashboard.replicaCount` is 2. Dashboard service port 80. Controller and dashboard each request 25m and 256Mi. | `FairwindsOps/charts`, `stable/goldilocks/` |
| KEDA chart 2.21.1, app 2.21.1. KEDA v2.21 is tested on Kubernetes v1.34 to v1.36. The cluster is v1.37.0 (risk R2). KEDA runs three Deployments, 100m each by default. | `kedacore/charts`, `keda/Chart.yaml`; `keda.sh/docs/2.21/operate/cluster/` |
| KWOK charts `kwok` 0.3.0 and `stage-fast` 0.3.0, app v0.8.0, repository `https://kwok.sigs.k8s.io/charts/`. The chart README says to set `hostNetwork: true` on a kind cluster. A fake node is a `v1.Node` with annotation `kwok.x-k8s.io/node: fake`, label `type: kwok` and taint `kwok.x-k8s.io/node=fake:NoSchedule`. | `kubernetes-sigs/kwok`, `charts/kwok/`; `kwok.sigs.k8s.io/docs/user/kwok-manage-nodes-and-pods/` |
| Cluster Autoscaler had a KWOK provider with a Helm install (`--set cloudProvider=kwok` on the `cluster-autoscaler` chart). The README exists at tag `cluster-autoscaler-1.35.0`. On `master` the folder `cluster-autoscaler/cloudprovider/kwok` is gone: the cloud providers moved out in 2026 (issue 10105, pull requests 10139 and 10799). Where the provider is now, and which image has it for Kubernetes 1.37, is not verified (gate G1). | `kubernetes/autoscaler` |
| Karpenter with KWOK needs a clone, Go and `ko` (milestone 1, risk R8). It is not in this plan (open question Q2). | `.agents/plans/m1-chapters.md` |

## Shared contracts

C1 to C8 are in `.agents/plans/m1-chapters.md`. All paths are relative to `kubernetes-tutorial/`.

### Changes to milestone 1 contracts

- **C2 rule 5, folder names.** `07-metrics-server`, `08-vpa`, `09-goldilocks`, `10-hpa`, `11-keda`, `12-nodes`, `13-cluster-autoscaler`.
- **C2 rule 6, releases and namespaces.** `metrics-server` in `kube-system`. `vpa` in `vpa`. `goldilocks` in `goldilocks`. `keda` in `keda`. `kwok` and `kwok-stage-fast` in `kube-system`. `cluster-autoscaler` in `kube-system`. A local chart release has the name of its demo namespace (C11).
- **C2 files.** A chapter with two upstream charts names the second values file `<chart>-values.yaml`. A chapter can declare one more variable in its own `NN-slug.tf` when the learner must change a number (only `fake_nodes` in this plan).
- **C4, idle.** The line "Idle cost needs about 15 minutes to settle" is wrong. REC-2048 measured `__idle__` at about 253 USD a month 5 minutes after the apply. A check can assert an idle or node cost number as a range, after the usual poll (10 seconds, up to 5 minutes).
- **C6, local ports.** Goldilocks dashboard: 8080.
- **C7, one more line.** `git diff --stat main -- versions.tf .terraform.lock.hcl` prints nothing.

### C9. Local chart for the objects of a chapter

```text
NN-slug/chart/Chart.yaml        apiVersion v2, name <slug>-objects, version 0.1.0
NN-slug/chart/values.yaml       only the numbers that the README talks about
NN-slug/chart/templates/*.yaml  plain manifests, as in container-cost-allocation/charts/teams
```

- `NN-slug.tf` installs it with `chart = "${path.module}/NN-slug/chart"`, the same way as chapter 02.
- The release of a local chart has `depends_on` on the release that owns its CRD or controller. Terraform then removes the objects before the controller. Without this, a ScaledObject finalizer blocks the destroy.
- A custom resource is never in the same release as its CRD: Helm checks the kind before it installs the CRD.
- No chart from a third party for raw manifests (`bedag/raw` and similar). A local chart is shorter, and the learner reads the manifest in the chapter folder.
- The C3 glob does not read inside `chart/`.

### C10. A check can drive the demo of its own chapter

A scaling chapter proves nothing without load. The check of chapters 10, 11 and 13:

1. Reads the replica count of the load source of its own chapter and sets a `trap` that restores it on exit.
2. Turns the load on with `kubectl scale` (the same command as in the README).
3. Polls (10 seconds, up to 5 minutes for each phase) for the scale-up, and prints what it saw.
4. Turns the load off. It does not wait for the scale-down, except where the ticket says so.

It changes nothing outside the demo namespace of its chapter. Checks 07, 08, 09 and 12 only read.

### C11. Demo workloads and the request budget

- A demo workload is in the local chart of its chapter and in its own namespace: `hpa-demo`, `keda-demo`, `ca-demo`.
- It has no `team` label. OpenCost puts it in `__unallocated__` when you group by `label:team`, and you find it with `aggregate=namespace`. Reason: a fifth `team` value breaks the check of chapter 05 (it wants exactly 4 series), and the numbers of the four teams in chapters 02 to 06 must not move. The README says this in Notes.
- No ticket changes the four teams, their namespaces or their requests.
- Images: `busybox:1.37.0` (already in the cluster) and `registry.k8s.io/pause` (tag from the brief). Another image needs a line in the ticket report.
- Request budget. At chapter 06 the node has 5.82 of 8 vCPU requested. The alert of chapter 06 fires while the idle share is above 20%, so the requests must stay below 6.4 vCPU. Each chapter sets `resources` in its values and stays in its budget at rest (load off):

| Chapter | CPU requests added at rest | How |
| :-- | :-- | :-- |
| 07 | 50m | metrics-server 50m |
| 08 | 25m | recommender 25m. No updater, no admission controller. |
| 09 | 50m | controller 25m, dashboard 1 replica 25m |
| 10 | 50m | `web` 1 replica at 50m. Load source at 0 replicas. Max 4 replicas. |
| 11 | 75m | operator, metrics server and webhooks 25m each. `queue` and `worker` at 0 replicas. Max 3 workers at 25m. |
| 12 | 50m | KWOK controller. Fake nodes use no real CPU. |
| 13 | 50m | Cluster Autoscaler |
| Sum | 350m | 6.17 of 8 vCPU. Idle share 22.9%. |

### C12. VPA stays in mode Off

- Chapter 08 installs only the recommender. Every VPA object in the tutorial has `updatePolicy.updateMode: "Off"`.
- Reason: a VPA that changes a team pod changes the numbers that the checks of chapters 02, 04 and 05 assert.
- Goldilocks makes its own VPA objects in mode Off. Chapter 08 writes one VPA object by hand, for `checkout`. So `checkout` has two VPA objects from chapter 09 on. Two objects in mode Off change no pod. The brief confirms this, and the README of chapter 09 says it.

### C13. Fake nodes

- A fake node has the label `type=kwok`, the annotation `kwok.x-k8s.io/node: fake` and the taint `kwok.x-k8s.io/node=fake:NoSchedule`. Name: `kwok-node-<n>`. Size: 4 vCPU, 16Gi.
- `12-nodes.tf` declares `fake_nodes` (number, default 1, validation 0 to 3). The learner removes the node with `terraform apply -var chapter=12 -var fake_nodes=0`.
- A query or a check that means "real nodes" filters `type!=kwok`.
- Known limit: while a fake node exists, the checks of chapters 01 and 03 can fail. Check 01 wants exactly one node. Check 03 reads the first cAdvisor target, and a fake node has no kubelet. The README of chapter 12 says: set `fake_nodes=0` before you run an earlier check. See open question Q6.
- Every README of chapters 10 to 13 has one line in Notes that starts with "Simulated:" and says what is not real.

## REC-2049: Root for milestone 2 and chapter 07 (metrics-server)

- **Description.** Raise the upper bound of `chapter` in `variables.tf` from 6 to 12 (condition, error message). Add rows 07 to 12 to the table in `README.md` of the tutorial, and change the first paragraph so that it names the second part (right-size and scale). Install the `metrics-server` chart 3.14.0 in `kube-system` with `--kubelet-insecure-tls` (Trap 5) and a 50m request. The chapter teaches: metrics-server holds only the last value of usage, `kubectl top` reads it, and HPA and VPA need it. The learner compares `kubectl top pod -n checkout` with the request of 1800m.
- **Definition of Done.** C7 passes for `07-metrics-server`. After `terraform apply -auto-approve -var chapter=7`, `./07-metrics-server/check.sh` exits 0: the APIService `v1beta1.metrics.k8s.io` is `Available`, `kubectl get --raw /apis/metrics.k8s.io/v1beta1/nodes` returns one node, and the pod of `checkout` reports CPU usage above 100m. The plan from chapter 6 to 7 adds exactly 1 resource. `terraform apply -var chapter=13` fails with the validation message. `grep -cE '^\| (0[789]|1[0-2]) ' README.md` is 6. CPU requests on the node rise by at most 50m (`kubectl describe node`).
- **Failing check.** `terraform plan -var chapter=7` fails today: "chapter must be a whole number from 1 to 6". Then `./07-metrics-server/check.sh` exits non-zero at `chapter=6` (APIService not found).
- **Target files.** `kubernetes-tutorial/variables.tf`, `kubernetes-tutorial/README.md`, `kubernetes-tutorial/07-metrics-server.tf`, `07-metrics-server/values.yaml`, `07-metrics-server/README.md`, `07-metrics-server/check.sh`.
- **Depends on.** Nothing.
- **Briefs.** `metrics-server`.
- **Owner.** `engineer-infra`. Wave 1.

## REC-2050: Fix AGENTS.md

- **Description.** Three edits. (1) Trap 3 is wrong. New text: OpenCost shows `__idle__` about 5 minutes after the apply (REC-2048 measured about 253 USD a month). In the first minutes the API can return an empty or a negative row, so a check polls. (2) Paths and Commands name both plans: C1 to C8 in `.agents/plans/m1-chapters.md`, C9 to C13 in `.agents/plans/m2-optimization.md`. (3) Rules, first line: an object that no upstream chart makes goes in a local chart `NN-slug/chart/` (C9). Change nothing else.
- **Definition of Done.** `grep -c '15 minutes' AGENTS.md` prints 0. `grep -q 'm2-optimization.md' AGENTS.md`, `grep -q '253' AGENTS.md` and `grep -q 'NN-slug/chart' AGENTS.md` pass. `grep -c '^## ' AGENTS.md` is still 6. `git diff --stat` for the ticket lists only `AGENTS.md`.
- **Failing check.** `! grep -q '15 minutes' AGENTS.md && grep -q 'm2-optimization.md' AGENTS.md` fails today.
- **Target files.** `AGENTS.md`.
- **Depends on.** Nothing.
- **Owner.** `scribe`. Wave 1.

## REC-2051: Chapter 08 (vpa)

- **Description.** Two releases. `vpa`: chart `vertical-pod-autoscaler` 0.18.0 from `https://kubernetes.github.io/autoscaler` in namespace `vpa`, recommender only (updater and admission controller off, value names from the brief), recommender request 25m, and CRDs that go away with the release (`crds.keep: false`, from the brief). `vpa-objects`: local chart `08-vpa/chart` (C9) with one `VerticalPodAutoscaler` for the Deployment `checkout` in namespace `checkout`, mode Off (C12). The chapter teaches: target, lower bound and upper bound; the gap in money, (request minus target) in vCPU times 100 USD a month; and why mode Off is the first step. The engineer measures the gap of `checkout` and writes the measured number in the README (the duty cycle uses about 0.9 core of 1.8).
- **Definition of Done.** C7 passes for `08-vpa`. After the apply with `chapter=8`, `./08-vpa/check.sh` exits 0: the VPA `checkout` has a CPU target in `.status.recommendation`, the target is above 0 and below 1800m, and the check prints the gap in USD a month. No updater and no admission controller pod exists (`kubectl -n vpa get pods` shows one pod). The pod of `checkout` still requests 1800m. After `terraform apply -var chapter=7`, `kubectl get crd | grep -c verticalpodautoscaler` prints 0. The engineer measures the time to the first recommendation: if it is above 4 minutes, this check polls up to 10 minutes and the README says so.
- **Failing check.** `./08-vpa/check.sh` exits non-zero at `chapter=7` (the resource type `verticalpodautoscalers` is not known).
- **Target files.** `kubernetes-tutorial/08-vpa.tf`, `08-vpa/values.yaml`, `08-vpa/chart/Chart.yaml`, `08-vpa/chart/values.yaml`, `08-vpa/chart/templates/vpa.yaml`, `08-vpa/README.md`, `08-vpa/check.sh`.
- **Depends on.** REC-2049 (the recommender reads the metrics API).
- **Briefs.** `vpa`, `terraform-provider-helm` (local chart and CRD order).
- **Owner.** `engineer-infra`. Wave 2.

## REC-2052: Chapter 09 (goldilocks)

- **Description.** One release: chart `goldilocks` 11.3.2 from `https://charts.fairwinds.com/stable` in namespace `goldilocks`. Values: `vpa.enabled: false` and `metrics-server.enabled: false` (chapters 07 and 08 own them), `controller.flags.on-by-default: true`, `dashboard.replicaCount: 1`. `depends_on` the `vpa` release. The chapter teaches: Goldilocks writes one VPA object in mode Off for each workload and shows requests against recommendations on one page. You wrote one object in chapter 08; a team with 200 workloads needs a tool. The learner opens the dashboard with a port-forward on 8080 and reads the four teams, and also the platform services (Prometheus, Grafana) that have requests too.
- **Definition of Done.** C7 passes for `09-goldilocks`. After the apply with `chapter=9`, `./09-goldilocks/check.sh` exits 0: each of the four team namespaces has a VPA object that Goldilocks made (label from the brief) with a CPU target, every VPA object in the cluster has mode Off, and the dashboard page (through the API server proxy) contains the text `checkout`. CPU requests rise by at most 50m. The README Notes say that `checkout` has two VPA objects (C12), and that Goldilocks objects stay until chapter 7 or lower removes the CRD.
- **Failing check.** `./09-goldilocks/check.sh` exits non-zero at `chapter=8` (namespace `goldilocks` not found).
- **Target files.** `kubernetes-tutorial/09-goldilocks.tf`, `09-goldilocks/values.yaml`, `09-goldilocks/README.md`, `09-goldilocks/check.sh`.
- **Depends on.** REC-2051.
- **Briefs.** `goldilocks`, `vpa`.
- **Owner.** `engineer-infra`. Wave 3.

## REC-2053: Chapter 10 (hpa)

- **Description.** One release: local chart `10-hpa/chart` in namespace `hpa-demo` (C9, C11). It holds a Deployment `web` (request 50m, limit 100m, no `replicas` field), a Service, a Deployment `load` with 0 replicas (a busybox loop of `wget` calls to `web`), and a `HorizontalPodAutoscaler` (`autoscaling/v2`, CPU utilization target 50%, min 1, max 4, scale-down stabilization 60 seconds). `web` must use CPU for each request. First choice: `registry.k8s.io/hpa-example` from the Kubernetes walkthrough, if `docker manifest inspect` shows the architecture of the laptop. If not: `busybox:1.37.0` with `httpd` and a CGI script from a ConfigMap that counts in a loop. The chapter teaches: utilization is usage divided by request, so a wrong request gives a wrong scale; the formula of desired replicas; replicas times request is what you pay.
- **Definition of Done.** C7 passes for `10-hpa`. After the apply with `chapter=10`, `./10-hpa/check.sh` exits 0 (C10): the HPA reports a current CPU metric (this proves chapter 07), the check starts the load, the HPA reaches 2 or more replicas within 5 minutes, and the check stops the load. After the check, `kubectl -n hpa-demo get deployment load -o jsonpath='{.spec.replicas}'` prints 0. By hand once: `web` is back at 1 replica within 5 minutes after the load stops. CPU requests at rest rise by at most 50m. The pods have no `team` label.
- **Failing check.** `./10-hpa/check.sh` exits non-zero at `chapter=9` (namespace `hpa-demo` not found).
- **Target files.** `kubernetes-tutorial/10-hpa.tf`, `10-hpa/chart/Chart.yaml`, `10-hpa/chart/values.yaml`, `10-hpa/chart/templates/web.yaml`, `10-hpa/chart/templates/load.yaml`, `10-hpa/chart/templates/hpa.yaml`, `10-hpa/README.md`, `10-hpa/check.sh`.
- **Depends on.** REC-2049.
- **Briefs.** `kubernetes-hpa`.
- **Owner.** `engineer-infra`. Wave 4.

## REC-2054: Chapter 11 (keda)

- **Description.** Two releases. `keda`: chart `keda` 2.21.1 from `https://kedacore.github.io/charts` in namespace `keda`, each of the three Deployments at a 25m request. `keda-demo`: local chart `11-keda/chart` (C9, C11) with a Deployment `queue` (pause image, 0 replicas, 1m request: each pod stands for one waiting message), a Deployment `worker` (busybox `sleep`, 25m request, no `replicas` field) and a `ScaledObject` for `worker`: min 0, max 3, polling 15 seconds, cooldown 30 seconds, one `prometheus` trigger on the Prometheus of chapter 03 with a query that counts the `queue` replicas (with a `job` filter, Trap 2) and threshold 1. First step of the ticket: install KEDA on the v1.37.0 cluster and read the operator log, because KEDA 2.21 is tested only to v1.36 (R2). If the operator does not start, stop and report. The chapter teaches: KEDA makes and owns an HPA; a trigger is a number from outside the pod; with nothing to do the worker is at zero and costs zero in OpenCost; the cron trigger turns a test environment off at night (named in Notes, not run).
- **Definition of Done.** C7 passes for `11-keda`. After the apply with `chapter=11`, `./11-keda/check.sh` exits 0 (C10): the ScaledObject is `Ready`, `worker` is at 0 replicas within 5 minutes, the check sets `queue` to 2, `worker` reaches 1 or more replicas within 5 minutes, and the check sets `queue` back to 0. By hand once: `worker` is back at 0 within 5 minutes. `terraform apply -var chapter=10` ends without a stuck finalizer. CPU requests at rest rise by at most 75m. The README has the "Simulated:" line for the queue.
- **Failing check.** `./11-keda/check.sh` exits non-zero at `chapter=10` (the resource type `scaledobjects` is not known).
- **Target files.** `kubernetes-tutorial/11-keda.tf`, `11-keda/values.yaml`, `11-keda/chart/Chart.yaml`, `11-keda/chart/values.yaml`, `11-keda/chart/templates/queue.yaml`, `11-keda/chart/templates/worker.yaml`, `11-keda/chart/templates/scaledobject.yaml`, `11-keda/README.md`, `11-keda/check.sh`.
- **Depends on.** REC-2049 (the chapter bound). It needs the Prometheus of chapter 03, which is merged. It does not need chapters 08 to 10.
- **Briefs.** `keda`, `prometheus-chart` (exists: service address, job names).
- **Owner.** `engineer-infra`. Wave 3.

## REC-2055: Chapter 12 (nodes, with KWOK)

- **Description.** Three releases. `kwok`: chart `kwok` 0.3.0 from `https://kwok.sigs.k8s.io/charts/` in `kube-system` with `hostNetwork: true` and a 50m request. `kwok-stage-fast`: chart `stage-fast` 0.3.0, `depends_on` `kwok`. `fake-nodes`: local chart `12-nodes/chart` (C9) with one `Node` template in a `range` over `count`, per C13; the count comes from `var.fake_nodes`. First step of the ticket, before the README: apply, wait 5 minutes, and record (a) `node_total_hourly_cost` and `node_cpu_hourly_cost` for the fake node in Prometheus (`job="opencost"`), and (b) `__idle__` from the allocation API with `includeIdle=true`, with 1 fake node and with 0. This settles whether OpenCost prices a fake node. Branch A (it does): the chapter reads the node cost and the idle cost in OpenCost. Branch B (it does not): the chapter reads `kube_node_status_allocatable` in Prometheus, multiplies by the price of chapter 04 in PromQL, and Notes say that OpenCost needs a real kubelet. In both branches the learner sees the idle share of the chapter 06 alert go up with the node and back down without it. The chapter teaches: a node is the unit that you pay for; an empty node is 100% idle cost; requests decide how many nodes you need; an autoscaler does by rule what you do here by hand (Cluster Autoscaler, Karpenter). Notes state the limit of C13 for checks 01 and 03.
- **Definition of Done.** C7 passes for `12-nodes`. After the apply with `chapter=12`, `./12-nodes/check.sh` exits 0: one node with `type=kwok` is `Ready` with 4 allocatable CPUs, no pod of the teams or of a platform service is on it, and the cost assertion of the chosen branch holds (branch A: `node_cpu_hourly_cost` of the fake node is 0.137 within 1%; branch B: the PromQL cost of the cluster is about 400 USD a month higher than with real nodes only). After `terraform apply -var chapter=12 -var fake_nodes=0`, `kubectl get nodes -l type=kwok --no-headers | wc -l` prints 0 and `./01-cluster/check.sh` exits 0. `terraform validate` refuses `fake_nodes=4`. The ticket report gives the measured numbers of the first step and names the branch.
- **Failing check.** `./12-nodes/check.sh` exits non-zero at `chapter=11` (no node with `type=kwok`).
- **Target files.** `kubernetes-tutorial/12-nodes.tf`, `12-nodes/values.yaml`, `12-nodes/chart/Chart.yaml`, `12-nodes/chart/values.yaml`, `12-nodes/chart/templates/node.yaml`, `12-nodes/README.md`, `12-nodes/check.sh`.
- **Depends on.** REC-2049 (the chapter bound). It needs OpenCost of chapter 04, which is merged.
- **Briefs.** `kwok`, `opencost` (node cost, extended).
- **Owner.** `engineer-infra`. Wave 2.

## REC-2056: Chapter 13 (cluster-autoscaler with the KWOK provider), behind gate G1

- **Gate G1.** The main session reads the brief `cluster-autoscaler-kwok` and starts this ticket only if all three are true: (1) a published `cluster-autoscaler` chart version takes `cloudProvider=kwok`; (2) a published image for Kubernetes 1.37 contains the KWOK provider; (3) the install needs only Helm (no clone, no Go, no `ko`, no `kubectl apply`). If one is false, the ticket is cancelled, the bound of `chapter` stays 12, and REC-2057 and REC-2058 stop at chapter 12.
- **Description.** Raise the bound of `chapter` to 13 and add row 13 to the tutorial `README.md`. Two releases. `cluster-autoscaler`: the chart and version from the brief, in `kube-system`, KWOK provider, 50m request, scale-down timers at 1 minute (flag names from the brief), `depends_on` `kwok`. `ca-demo`: local chart `13-cluster-autoscaler/chart` (C9, C11) with a Deployment `batch` at 0 replicas (pause image, 1 vCPU request for each pod, a toleration for the C13 taint and a node selector for the node group of the autoscaler) and, if the provider reads its node template from a ConfigMap, that ConfigMap (4 vCPU nodes, C13 labels, one more label for the group). The fake node of chapter 12 is not in the group. The chapter teaches: pods that do not fit make the autoscaler add a node; a node that nobody needs for the set time goes away; the cost in OpenCost follows (branch of REC-2055). Notes name Karpenter and say why it does not run here.
- **Definition of Done.** C7 passes for `13-cluster-autoscaler`. After the apply with `chapter=13`, `./13-cluster-autoscaler/check.sh` exits 0 (C10): the check sets `batch` to 6 replicas, at least 2 nodes of the group are `Ready` and all 6 pods are `Running` within 5 minutes, the check sets `batch` to 0, and the nodes of the group are gone within 5 minutes. The real node keeps all its pods. CPU requests on the real node rise by at most 50m. `terraform apply -var chapter=12` removes the autoscaler and leaves no node of the group.
- **Failing check.** `terraform plan -var chapter=13` fails after REC-2049 (bound 12). Then `./13-cluster-autoscaler/check.sh` exits non-zero at `chapter=12` (Deployment `batch` not found).
- **Target files.** `kubernetes-tutorial/variables.tf`, `kubernetes-tutorial/README.md`, `kubernetes-tutorial/13-cluster-autoscaler.tf`, `13-cluster-autoscaler/values.yaml`, `13-cluster-autoscaler/chart/Chart.yaml`, `13-cluster-autoscaler/chart/values.yaml`, `13-cluster-autoscaler/chart/templates/batch.yaml`, `13-cluster-autoscaler/chart/templates/node-templates.yaml` (only if needed), `13-cluster-autoscaler/README.md`, `13-cluster-autoscaler/check.sh`.
- **Depends on.** REC-2055, gate G1.
- **Briefs.** `cluster-autoscaler-kwok`, `kwok`.
- **Owner.** `engineer-infra`. Wave 4.

## REC-2057: Edit the READMEs of milestone 2

- **Description.** Check and fix the chapter READMEs 07 to 12 (and 13 if it landed) and the tutorial `README.md` against Skill `my-voice`. Keep every command, number, version and heading. Check that each chapter teaches one idea, that the first line names the chapter before it, and that chapters 10 to 13 have the "Simulated:" line.
- **Definition of Done.** The README part of C7 passes for each new chapter. `git diff --stat` for the ticket lists only `README.md` files under `kubernetes-tutorial/`. No line inside a code fence changed. `for n in 10 11 12; do grep -qE '^(- )?Simulated:' $n-*/README.md || echo "missing: $n"; done` prints nothing.
- **Failing check.** The `my-voice` check of the editor reports findings on the READMEs as the engineers left them. If it reports none, the ticket closes with no change.
- **Target files.** `kubernetes-tutorial/README.md`, `kubernetes-tutorial/0[7-9]-*/README.md`, `kubernetes-tutorial/1[0-3]-*/README.md`.
- **Depends on.** REC-2049, REC-2051 to REC-2056.
- **Owner.** `editor`. Wave 5.

## REC-2058: Walk the whole tutorial from zero

- **Description.** On the merged milestone branch, with no kind cluster running. Top is 12, or 13 if REC-2056 landed. (1) Apply chapters 1 to top in order and run the check of each chapter after its apply. (2) At `chapter=11`, run the checks 01 to 10 again: milestone 2 must not break an earlier chapter. Record `kubectl describe node` (allocated CPU and memory) and `docker stats --no-stream`. (3) At the top, with `fake_nodes=0`, run checks 01 to 06 again. (4) Walk down to chapter 6 and check that each step removes only the chapter above (known exception: Goldilocks VPA objects stay until chapter 7). (5) `terraform destroy`. Follow the How section of each new README by hand once.
- **Definition of Done.** Every check exits 0 in steps 1 to 3. At `chapter=11` at rest, CPU requests are at most 6.3 vCPU and the node container uses at most 6 GB. At `chapter=7`, no VPA CRD exists. At `chapter=6`, the APIService `v1beta1.metrics.k8s.io` does not exist. `kind get clusters` prints nothing at the end. The report gives the measured numbers, and the main session writes them into the tutorial `README.md` prerequisites.
- **Failing check.** The Demo loop of the header fails on `main` today (`chapter=7` is refused).
- **Target files.** None. A defect goes back to the ticket of its chapter.
- **Depends on.** REC-2057.
- **Owner.** `tester`. Wave 6.

## Waves

No two tickets in one wave touch the same file. At most two lanes need a cluster at the same time (C8).

| Wave | Tickets | Clusters | Note |
| :-- | :-- | :-- | :-- |
| 1 | REC-2049, REC-2050 | 1 | Contracts: the chapter bound, the tutorial README table, `AGENTS.md`. REC-2050 needs no cluster. |
| 2 | REC-2051 (08 vpa), REC-2055 (12 nodes) | 2 | REC-2055 is first because it carries the largest unknown and it gates REC-2056. Its worktree has no chapters 08 to 11: `-var chapter=12` builds 1 to 7 and 12. |
| 3 | REC-2052 (09 goldilocks), REC-2054 (11 keda) | 2 | REC-2052 needs REC-2051. REC-2054 carries risk R2. |
| 4 | REC-2053 (10 hpa), REC-2056 (13 cluster-autoscaler) | 2 | REC-2056 only if G1 passed. Only REC-2056 touches `variables.tf` and the tutorial `README.md` in this wave. |
| 5 | REC-2057 | 0 | Text only. |
| 6 | REC-2058 | 1 | Slow suite. It is the first run of the full chain 1 to top. |

A lane builds its chapter without the chapters of the other lane. The full chain is proven only in wave 6.

## Resource budget (8 vCPU, 12 GB)

- Measured at chapter 06 (REC-2048): 5.82 of 8 vCPU requested, 1.7 GiB used.
- CPU requests: C11 gives each chapter its budget. Sum 350m, so 6.17 vCPU at rest. Peak with the load of chapter 10 on: plus 150m, 6.32 vCPU. Both are below 6.4, the line where the alert of chapter 06 stops.
- Without `resources` in the values, the chart defaults add more. Checked today: KEDA 3 times 100m and Goldilocks 3 times 25m (with 2 dashboard replicas) are 375m alone. With metrics-server, VPA, KWOK and the demo workloads the requests pass 6.4 vCPU, and the alert of chapter 06 stops. The other defaults are not verified: the briefs give them. So every chapter sets `resources`, and a ticket that cannot stay in its budget reports it.
- Memory: estimate plus 0.8 GiB real use for all of milestone 2. REC-2058 measures it.
- Real CPU: the teams burn about 2.4 cores in each cluster. Two lanes use about 6 of the 8 cores. A load test in both lanes at the same time can be slow: if a check of wave 4 is unstable, run REC-2053 and REC-2056 one after the other.
- Fake nodes and fake pods use no real CPU or memory.

## Risks

- **R1. The official VPA chart says "under development".** It is the only chart with VPA 1.8.x. Use it, recommender only, version pinned. Fallback: the Fairwinds `vpa` chart 5.2.1 with the image tag set to 1.8.1, if the brief shows that it works. The operator decides (Q3).
- **R2. KEDA 2.21 is tested on Kubernetes v1.34 to v1.36.** The cluster is v1.37.0. REC-2054 starts with a smoke test. If it fails: stop and report. Do not lower `kubernetes_version` without the operator (Q4).
- **R3. OpenCost and a fake node.** Not verified. REC-2055 measures first and has two branches, so the chapter lands in both cases.
- **R4. Cluster Autoscaler KWOK provider.** Its home after the 2026 move is not verified. Gate G1 keeps the risk out of the must-land list.
- **R5. Fake nodes and earlier checks.** See C13. DaemonSet pods (kube-proxy, kindnet, node-exporter) land on a fake node and look `Running`; Prometheus shows their targets as down. The README of chapter 12 says so.
- **R6. A check that changes the cluster (C10).** A check that is killed with `kill -9` leaves the load on. The README gives the one command that turns it off.
- **R7. First VPA recommendation can be late.** REC-2051 measures it and can raise the poll of its check to 10 minutes.
- **R8. Local chart and `helm_release`.** A changed template may not make a new plan when the chart version is the same. The brief confirms it. Until then: an engineer who edits a template raises `version` in `Chart.yaml` or runs `terraform apply -replace`.
- **R9. Goldilocks leaves VPA objects** when its release goes away. They are in mode Off and go with the CRD at chapter 7. Documented in chapter 09.
- **R10. Milestone 3.** Kyverno (a later chapter) refuses pods with no `team` label. The demo workloads of C11 have none. The plan of milestone 3 must handle this.

## Needs brief

The main session dispatches one docs-scout for each row before the wave that needs it. Firecrawl allows about 20 requests a minute for all agents together.

| Brief | Pinned version | Needed by | What to fetch |
| :-- | :-- | :-- | :-- |
| `metrics-server` | chart 3.14.0 (app 0.9.0), `https://kubernetes-sigs.github.io/metrics-server/` | REC-2049 | Values for `args` and `resources`; `--kubelet-insecure-tls`; Kubernetes 1.37 support; the raw paths of `metrics.k8s.io/v1beta1` and the usage format. |
| `vpa` | chart `vertical-pod-autoscaler` 0.18.0 (VPA 1.8.1), `https://kubernetes.github.io/autoscaler` | REC-2051, REC-2052 | Values that turn off the updater and the admission controller; recommender `resources`; `crds.enabled` and `crds.keep`; the VPA object (`targetRef`, `updatePolicy.updateMode`); the status fields; time to the first recommendation; minimum recommendation; two VPA objects in mode Off for one workload. |
| `goldilocks` | chart 11.3.2 (app v4.16.3; the README shows image tag v4.16.5: confirm), `https://charts.fairwinds.com/stable` | REC-2052 | `controller.flags` (`on-by-default`, namespace exclude), dashboard service name and port, names and labels of the VPA objects it makes, VPA 1.8.1 support. |
| `kubernetes-hpa` | Kubernetes 1.37 docs | REC-2053 | `autoscaling/v2` spec, `behavior.scaleDown.stabilizationWindowSeconds`, the replica formula, utilization against request, the walkthrough image and its architectures. |
| `keda` | chart 2.21.1, `https://kedacore.github.io/charts` | REC-2054 | `resources` values for the three Deployments; `ScaledObject` fields (`minReplicaCount`, `cooldownPeriod`, `pollingInterval`, `initialCooldownPeriod`); the `prometheus` trigger (`serverAddress`, `query`, `threshold`, `activationThreshold`); the name of the HPA it makes; status conditions; any statement on Kubernetes 1.37. |
| `kwok` | charts `kwok` 0.3.0 and `stage-fast` 0.3.0 (KWOK v0.8.0), `https://kwok.sigs.k8s.io/charts/` | REC-2055, REC-2056 | `hostNetwork` on kind, `resources`, the Node manifest and how capacity is set, what happens to DaemonSet pods, Kubernetes 1.37 support. |
| `cluster-autoscaler-kwok` | chart `cluster-autoscaler` for Kubernetes 1.37, `https://kubernetes.github.io/autoscaler` | Gate G1, REC-2056 | The three G1 questions. The new home of the KWOK provider (pull requests 10139 and 10799 in `kubernetes/autoscaler`). The ConfigMaps `kwok-provider-config` and `kwok-provider-templates`, the node group label key, the scale-down flags. |
| `opencost` (extend) | chart 2.5.34 (OpenCost 1.121.4) | REC-2055 | How node cost is built (`node_total_hourly_cost`, `node_cpu_hourly_cost`), `idleByNode`, `aggregate=node`. |
| `terraform-provider-helm` (extend) | `hashicorp/helm` 3.3.0 | REC-2051, REC-2053 to REC-2056 | Does a `helm_release` of a local chart make a new plan when a template changes; how to force it. |

## Not covered

- Chapters of milestone 3 (policy, quotas, budgets, gitops).
- VPA that changes pods (`Recreate`, `InPlaceOrRecreate`), the updater and the admission controller. See Q5.
- Karpenter. See Q2.
- A real queue for KEDA (Redis, RabbitMQ, a cloud queue) and the cron trigger as a running demo.
- More real kind nodes. A change of `kind_config` makes a new cluster and loses all data.
- New Grafana panels and new alert rules for milestone 2. The dashboard of chapter 05 is not changed.
- Any change to chapters 01 to 06, to `container-cost-allocation/` or to the plan of milestone 1.
- Linear tickets, commits and the pull request: the main session makes them.

## Open questions for the operator

Each question has a default. The plan is built on the defaults.

- **Q1. Chapter 13 (Cluster Autoscaler with fake nodes).** Add it behind gate G1? Default: yes. Milestone 3 chapters move by one.
- **Q2. Karpenter.** It needs Go and `ko` on the laptop, and a build from a clone. Default: no. Chapters 12 and 13 name it in Notes. Helm-only fallback: none found today.
- **Q3. VPA chart.** Use the official chart that says "under development"? Default: yes, recommender only.
- **Q4. KEDA on Kubernetes v1.37.0.** Outside the tested window. Default: try it; if the smoke test fails, the operator decides between a lower `kubernetes_version` and no chapter 11.
- **Q5. VPA in mode Off only.** No chapter applies a recommendation, because that moves the numbers of chapters 02 to 05. Default: accept. A later chapter can do it on a demo workload.
- **Q6. Fake node on by default in chapter 12.** Then checks 01 and 03 can fail until `fake_nodes=0`. Default: accept and document. Alternative: a two-line change in each of the two milestone 1 checks, so that they ignore `type=kwok`.
- **Q7. KEDA trigger.** A Prometheus query on a queue that is simulated with pods. Default: accept. Alternative: a Redis chart and a real list, which is one more service.
- **Q8. Demo workloads have no `team` label.** They show in `__unallocated__`. Default: accept (it keeps the checks of milestone 1 true).
