# FinOps for containers

You build a Kubernetes cluster on your laptop, one service per chapter. The 16 chapters are in three sections:

1. **Understand Kubernetes** (01 to 03): how the cluster runs and what you pay for.
2. **Allocate the cost** (04 to 06): what each team costs, and an alert when capacity sits idle.
3. **Optimize and govern the cost** (07 to 16): how to lower the cost and keep it low.

You need no cloud account, and it costs nothing.

## Prerequisites

| Tool | Why you need it |
| :-- | :-- |
| Docker | kind runs the Kubernetes node as a Docker container. Give Docker 8 CPUs and 12 GB. |
| Terraform 1.6 or newer | Creates the cluster and installs every chart. Tested with 1.17.1. |
| kubectl | Reads the cluster. |
| jq, curl | The check scripts and the cost script use them. |
| shellcheck | Optional. Lints the check scripts. |

You do not need the kind or Helm command lines. The Terraform providers include them.

```bash
brew install terraform kubectl jq shellcheck   # macOS
docker info --format '{{.NCPU}} CPUs'
```

You should see `8 CPUs`.

## How the chapter variable works

The 16 chapters are one Terraform root. Each chapter is one file `NN-slug.tf` in this folder, and one folder `NN-slug/` in its section with its notes and its check. Run every command from this folder, `finops-for-containers/`. The variable `chapter` says how far to build.

```bash
terraform init
terraform apply -var chapter=1
./1-kubernetes/01-cluster/check.sh
```

Go to the next chapter with a higher number. `terraform plan -var chapter=2` shows only the resources of chapter 2. That plan is the diff you read.

```bash
terraform apply -var chapter=2
```

A variable that you leave out of an apply goes back to its default. `export TF_VAR_<name>=<value>` keeps it for every apply in that shell.

A lower number removes the later chapters. Prometheus data stays until you go down to chapter 2 or lower. A lower number never removes the cluster. Only `terraform destroy` removes it.

## The chapters

Do the chapters in order, one by one. Each one needs the services of the chapters before it.

### 1. Understand Kubernetes

See how a cluster runs: the node you pay for, the pods that reserve its capacity, and the metrics that show real usage.

| No | Chapter | One idea |
| :-- | :-- | :-- |
| 01 | [cluster](1-kubernetes/01-cluster/README.md) | A cluster is capacity that you pay for. Terraform creates a kind cluster. |
| 02 | [workloads](1-kubernetes/02-workloads/README.md) | A request reserves capacity. A label names the owner. |
| 03 | [prometheus](1-kubernetes/03-prometheus/README.md) | Usage and requests are time series. Compare them with PromQL. |

### 2. Allocate the cost

Turn capacity into money, and give each team its part.

| No | Chapter | One idea |
| :-- | :-- | :-- |
| 04 | [opencost](2-allocation/04-opencost/README.md) | Cost is price times the greater of request and usage. Idle is capacity that nobody requested. |
| 05 | [grafana](2-allocation/05-grafana/README.md) | A dashboard shows cost per team to the people who pay. |
| 06 | [alertmanager](2-allocation/06-alertmanager/README.md) | An alert turns a cost number into an action. |

The [lab](2-allocation/lab/README.md) is the same idea in one apply: one cluster, OpenCost and the cost tables of four teams. It is optional. Use it to repeat the section, or when you have only half an hour. It goes with the guide "FinOps for Containerized Environments: How to Allocate Their Costs".

### 3. Optimize and govern the cost

Chapters 07 to 12 lower the cost: right-size the requests, scale the pods, remove a node. Chapters 13 to 16 keep it low: a policy, a quota, a budget and git.

| No | Chapter | One idea |
| :-- | :-- | :-- |
| 07 | [metrics-server](3-optimization/07-metrics-server/README.md) | The resource metrics API gives usage now. `kubectl top`, HPA and VPA read it. |
| 08 | [vpa](3-optimization/08-vpa/README.md) | VPA recommends a request from real usage. The gap between request and recommendation is money. |
| 09 | [goldilocks](3-optimization/09-goldilocks/README.md) | One page with a recommendation for every workload. |
| 10 | [hpa](3-optimization/10-hpa/README.md) | HPA adds replicas when usage is above a share of the request. |
| 11 | [keda](3-optimization/11-keda/README.md) | KEDA scales on a number from outside the pod, and down to zero. Zero replicas cost zero. |
| 12 | [nodes](3-optimization/12-nodes/README.md) | A node is the unit that you pay for. Add one and the idle cost goes up. Remove it and the cost goes down. |
| 13 | [policy](3-optimization/13-policy/README.md) | A policy refuses a pod that has no owner and no request, so no cost goes unallocated. |
| 14 | [quotas](3-optimization/14-quotas/README.md) | A quota caps what a team can request, so the cost of a team has a ceiling. |
| 15 | [budgets](3-optimization/15-budgets/README.md) | A budget is a number per team. An alert fires when the cost is above it. |
| 16 | [gitops](3-optimization/16-gitops/README.md) | Git holds the request of a workload. Argo CD puts the cluster back to what git says. |

## Clean up

```bash
terraform destroy -auto-approve
```

You should see `Resources: N destroyed`. N is the count of all the resources of the chapters that you built. Run `terraform state list` before the destroy to see that list. Docker removes the node container, and kind removes its context from `~/.kube/config`.

The tutorial cluster is named `finops-tutorial`. It does not touch the `finops-lab` cluster of the [lab](2-allocation/lab/README.md). Both clusters at once need more than 12 GB: destroy one before you build the other.
