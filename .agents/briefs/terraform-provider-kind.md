# Brief: terraform provider tehcyx/kind

Version: 0.13.0 (lockfile pin, `~> 0.13`). Checked 2026-12-11.

Sources:
- Docs: https://raw.githubusercontent.com/tehcyx/terraform-provider-kind/v0.13.0/docs/resources/cluster.md
  (same page: https://github.com/tehcyx/terraform-provider-kind/blob/v0.13.0/docs/resources/cluster.md)
- Schema: https://raw.githubusercontent.com/tehcyx/terraform-provider-kind/v0.13.0/kind/resource_cluster.go
- Registry page (https://registry.terraform.io/providers/tehcyx/kind/0.13.0/docs/resources/cluster) hit the Firecrawl rate limit and was not scraped. The GitHub docs at tag v0.13.0 are the registry source.

## `kind_cluster` arguments
- `name` (Required, ForceNew): cluster name.
- `node_image` (Optional, ForceNew): for example `kindest/node:v1.27.1`. Unset: kind default.
- `wait_for_ready` (Optional bool, default false, ForceNew): wait for the control plane to be ready.
- `kind_config` (Optional, max 1 block, ForceNew): nested block `kind`, `api_version`, `node { role, kubeadm_config_patches, extra_port_mappings {container_port, host_port} }`, `containerd_config_patches`.
- `kubeconfig_path` (Optional+Computed, ForceNew): default `<cwd>/<name>-config`. Use `pathexpand()` for `~`.

## Exported attributes (all strings, computed)
`endpoint`, `client_certificate`, `client_key`, `cluster_ca_certificate`, `kubeconfig`, `kubeconfig_path`, `context_name` (`kind-<name>`), `completed` (bool).
- `endpoint` and `completed` are in the schema (resource_cluster.go) but NOT listed in the docs page. They work in 0.13.0 (`main.tf` uses `endpoint`).
- Cert, key and CA are PEM text, not base64. Pass them straight to the helm `kubernetes` object.

## Snippet (works, same shape as container-cost-allocation/terraform/main.tf)
```hcl
resource "kind_cluster" "lab" {
  name           = "lab"
  node_image     = "kindest/node:v1.31.0"
  wait_for_ready = true
}
output "endpoint" { value = kind_cluster.lab.endpoint }
```

## Traps
- No in-place update. Any argument change destroys and recreates the cluster.
- `kind_config` is a block (`kind_config { ... }`). One docs example writes `kind_config = {`. The schema is a list block, so use the block form.
- Delete also removes the context from `~/.kube/config`.
- Breaking changes 0.x to 0.13: not checked (no installed-to-target gap; pinned at 0.13.0).
