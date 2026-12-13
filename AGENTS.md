# AGENTS.md — finops-how-demos

Project rules for agents. The team rules come from the plugin `team@oa-claude`.

## Tracker

Linear team `REC`, project [finops-how-demos](https://linear.app/recfo/project/finops-how-demos-32fae433bde8). One Linear project per GitHub repository.

## Stack

- Terraform 1.17.1 tested. `versions.tf` needs `>= 1.6`, `tehcyx/kind ~> 0.13` and `hashicorp/helm ~> 3.3`. The exact provider versions are in `.terraform.lock.hcl` (plan C1).
- kind node image `v1.37.0`. Docker with 8 CPUs and 12 GB.
- Every service is a Helm chart, installed with the Terraform `helm` provider.
- Scripts: bash, kubectl, jq, curl. Lint with shellcheck.

## Paths

- `finops-for-containers/`: one Terraform root with the 16 chapters. Each `NN-slug.tf` is in this folder, because Terraform reads only one folder. Each chapter folder `NN-slug/` is in its section: `1-kubernetes/` (01 to 03), `2-allocation/` (04 to 06), `3-optimization/` (07 to 16). Chapter file layout: plan contract C2 in `.agents/plans/m1-chapters.md`.
- `finops-for-containers/2-allocation/lab/`: the lab of the published guide, with its own Terraform root. Chapter 02 uses its chart `charts/teams`, and chapter 04 uses its `scripts/costs.sh`.
- `.agents/plans/`: one plan per milestone. `m1-chapters.md` holds C1 to C8. `m2-optimization.md` holds C9 to C13. `m3-governance.md` holds C14 to C18. The plans are a record from before REC-2067: they name the old folders `kubernetes-tutorial/` and `container-cost-allocation/`.
- `.agents/briefs/`: one docs brief per library.

## Commands

Run from `finops-for-containers/`. `<section>/NN-slug` is the chapter folder.

```bash
terraform fmt -check -recursive
terraform validate
shellcheck */*/check.sh 2-allocation/lab/scripts/costs.sh
terraform apply -auto-approve -var chapter=N            # build chapters 1 to N
./<section>/NN-slug/check.sh                            # exit 0 when the chapter works
terraform destroy -auto-approve                         # remove the cluster
```

The full check list of a chapter ticket is contract C7 in `.agents/plans/m1-chapters.md`. Chapters 07 to 12 add C9 to C13 from `.agents/plans/m2-optimization.md`. Chapters 13 to 16 add C14 to C18 from `.agents/plans/m3-governance.md`.

## Rules

- An object that no upstream chart makes goes in a local chart `<section>/NN-slug/chart/` (C9).
- A chapter never edits a file of an earlier chapter (C2 rule 3). Only the `helm` provider is allowed. A raw manifest goes through chart values. A new provider needs the operator (C2 rule 4).
- At most one lane has a cluster at a time. That lane sets `TF_VAR_cluster_name=finops-t<ticket number>` in its worktree and destroys its cluster when the ticket is done (C8).
- A chapter after 06 puts its recording rules in `serverFiles."recording_rules.yml"`, because Helm replaces lists (C15).
- No cloud account. Everything runs on a laptop.
- Pin every chart version.
- Never commit Terraform state or a kubeconfig.

## Traps

1. `kube_pod_labels` comes from the `opencost` scrape job. kube-state-metrics does not export pod labels by default.
2. `kube_pod_container_resource_requests` comes from kube-state-metrics and from OpenCost. A PromQL query must filter on `job`, or it counts the series twice.
3. OpenCost shows `__idle__` about 5 minutes after the apply (REC-2048 measured about 253 USD a month). In the first minutes the API can return an empty or a negative row, so a check polls.
4. The cluster has no metrics-server before chapter 07. `kubectl top`, HPA and VPA do not work.
5. metrics-server on kind needs `--kubelet-insecure-tls`. VPA 1.8.x supports Kubernetes 1.36 to 1.38.
