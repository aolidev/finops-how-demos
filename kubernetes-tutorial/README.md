# Kubernetes FinOps tutorial

You build a Kubernetes cluster on your laptop, one service per chapter. At the end you can read what each team costs and get an alert when capacity sits idle. The tutorial needs no cloud account and costs nothing.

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

The whole tutorial is one Terraform root. Each chapter is one file `NN-slug.tf` and one folder `NN-slug/` with its notes and its check. The variable `chapter` says how far to build.

```bash
terraform init
terraform apply -var chapter=1
./01-cluster/check.sh
```

Go to the next chapter with a higher number. `terraform plan -var chapter=2` shows only the resources of chapter 2. That plan is the diff you read.

```bash
terraform apply -var chapter=2
```

A lower number removes the later chapters. Prometheus data stays until you go down to chapter 2 or lower. A lower number never removes the cluster. Only `terraform destroy` removes it.

## The chapters

| No | Chapter | One idea |
| :-- | :-- | :-- |
| 01 | [cluster](01-cluster/README.md) | A cluster is capacity that you pay for. Terraform creates a kind cluster. |
| 02 | [workloads](02-workloads/README.md) | A request reserves capacity. A label names the owner. |
| 03 | [prometheus](03-prometheus/README.md) | Usage and requests are time series. Compare them with PromQL. |
| 04 | [opencost](04-opencost/README.md) | Cost is price times the greater of request and usage. Idle is capacity that nobody requested. |
| 05 | [grafana](05-grafana/README.md) | A dashboard shows cost per team to the people who pay. |
| 06 | [alertmanager](06-alertmanager/README.md) | An alert turns a cost number into an action. |

Do the chapters in order. Each one needs the services of the chapters before it.

## Clean up

```bash
terraform destroy -auto-approve
```

You should see `Resources: 1 destroyed` for chapter 1, and one more for each chapter that you built. Docker removes the node container, and kind removes its context from `~/.kube/config`.

The tutorial cluster is named `finops-tutorial`. It does not touch the `finops-lab` cluster of the [container-cost-allocation](../container-cost-allocation/) lab. Both clusters at once need more than 12 GB: destroy one before you build the other.
