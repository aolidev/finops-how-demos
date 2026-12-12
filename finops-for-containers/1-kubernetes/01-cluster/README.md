# Chapter 01: cluster

You need Docker and Terraform. After this chapter you can create and remove a Kubernetes cluster, and you know which number on it you pay for.

## Why

A cloud bill starts with machines. You pay for each machine all hours of the month, whether or not it works. In Kubernetes, the machines are **nodes**. Their CPU and memory are the **capacity** that you pay for. Before you can split a bill between teams, you must see the node and its capacity.

## What

This chapter adds one resource: a **kind** cluster. kind runs a full Kubernetes node inside one Docker container.

```text
laptop (Docker)
└── container "finops-tutorial-control-plane"   the node
    └── Kubernetes: API server, scheduler, kubelet
```

| File | What it does |
| :-- | :-- |
| `versions.tf` | Pins Terraform and the two providers, `tehcyx/kind` and `hashicorp/helm`. |
| `variables.tf` | The variables `chapter`, `cluster_name` and `kubernetes_version`. |
| `01-cluster.tf` | The cluster, and the settings that the `helm` provider uses later. |
| `outputs.tf` | The path of the kubeconfig file, which `kubectl` reads. |
| `1-kubernetes/01-cluster/check.sh` | Exits 0 when one node is Ready with 8 or more CPUs. |

## How

1. Create the cluster. The apply takes about 1 minute.

   ```bash
   terraform init
   terraform apply -var chapter=1
   ```

   You should see `Resources: 1 added`.

2. Run the check.

   ```bash
   ./1-kubernetes/01-cluster/check.sh
   ```

   You should see `ok: 1 node Ready, allocatable CPU 8`.

3. Point kubectl at the cluster.

   ```bash
   export KUBECONFIG="$(terraform output -raw kubeconfig_path)"
   kubectl get nodes
   ```

   You should see one node, `finops-tutorial-control-plane`, with status `Ready`.

4. Find the node in Docker.

   ```bash
   docker ps --filter name=finops-tutorial --format '{{.Names}}'
   ```

   You should see `finops-tutorial-control-plane`.

## Look for

Read the capacity of the node.

```bash
kubectl get nodes -o jsonpath='{.items[0].status.allocatable}'
```

You should see `cpu` set to `8` and `memory` set to about 12 GB. **Allocatable** is what the node offers to pods. In chapter 02, pods reserve parts of this number. In chapter 04, each reserved part gets a price.

Remove the cluster, and see that the node goes with it.

```bash
terraform destroy -auto-approve
docker ps --filter name=finops-tutorial
```

You should see an empty list. Run the apply again to get the cluster back.

## Notes

- The node is a Docker container. On a cloud provider the node is a virtual machine, and its size sets its price per hour. Here the "size" is the CPU limit of Docker, and the lab uses a price of 100 USD per vCPU per month.
- Capacity costs the same when the node is idle. This is why later chapters look for **idle** capacity: capacity that nobody requested.
- The cluster has no `count`. Every later chapter needs it, so a lower `chapter` never removes it.
- A change to `name`, `node_image` or `wait_for_ready` destroys and creates the cluster. The provider has no update in place.
- Allocatable CPU is below the CPU of the machine on a real node, because the system reserves some. kind reserves none, so the number is exactly the Docker CPU count. If you see less than 8, change the CPU setting of Docker. 8 or more passes the check.
- The kubeconfig is the file `finops-tutorial-config` in this folder. It holds a client key. The root `.gitignore` excludes it. Never commit it.

## Versions

| Part | Version |
| :-- | :-- |
| Terraform | 1.6 or newer, tested with 1.17.1 |
| `tehcyx/kind` provider | 0.13.0 |
| `hashicorp/helm` provider | 3.3.0 (used from chapter 02) |
| Node image | `kindest/node:v1.37.0` |

## Sources

- kind: https://kind.sigs.k8s.io/docs/user/quick-start/
- `kind_cluster` resource: https://registry.terraform.io/providers/tehcyx/kind/0.13.0/docs/resources/cluster
- Node allocatable: https://kubernetes.io/docs/tasks/administer-cluster/reserve-compute-resources/
