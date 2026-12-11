# Brief: terraform provider hashicorp/helm

Version: 3.3.0 (lockfile pin, `~> 3.3`). Checked 2026-12-11.

Sources:
- Resource: https://registry.terraform.io/providers/hashicorp/helm/3.3.0/docs/resources/release
- Provider: https://raw.githubusercontent.com/hashicorp/terraform-provider-helm/v3.3.0/docs/index.md
- v3 upgrade guide: https://raw.githubusercontent.com/hashicorp/terraform-provider-helm/v3.3.0/docs/guides/v3-upgrade-guide.md
- Needs Terraform >= 1.0 (protocol 6). Repo requires >= 1.6.

## Provider block (v3: `kubernetes` is an attribute, with `=`)
```hcl
provider "helm" {
  kubernetes = {
    host                   = kind_cluster.lab.endpoint
    client_certificate     = kind_cluster.lab.client_certificate
    client_key             = kind_cluster.lab.client_key
    cluster_ca_certificate = kind_cluster.lab.cluster_ca_certificate
  }
}
```
Other keys: `config_path`, `config_context`, `token`, `insecure`, `exec = {...}`. The provider does not read `KUBECONFIG`.
A local object also works: `kubernetes = local.cluster` (used in main.tf).

## `helm_release` arguments
- Required: `name` (max 53 chars), `chart` (name, local path, or .tgz URL).
- `repository` (String): URL, `oci://...` or repo name. Omit for a local chart.
- `version` (String): exact chart version. Unset: latest.
- `namespace` (String, default `default`), `create_namespace` (Bool, default false).
- `values` (List of String): raw YAML, for example `[file("${path.module}/values.yaml")]`.
- `set`, `set_list`, `set_sensitive`: lists of objects (see below).
- `timeout` (Number, seconds, default 300), `wait` (Bool, default true), `wait_for_jobs`, `atomic`, `cleanup_on_fail`.
- `depends_on`, `count`, `for_each` are standard Terraform meta-arguments. No helm-specific syntax.

## Snippets
```hcl
resource "helm_release" "prometheus" {
  name             = "prometheus"
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "prometheus"
  version          = "27.0.0"
  namespace        = "prometheus-system"
  create_namespace = true
  values           = [file("${path.module}/values-prometheus.yaml")]
  timeout          = 600
  set = [
    { name = "alertmanager.enabled", value = "false" },
    { name = "service.annotations.prometheus\\.io/port", value = "9127", type = "string" },
  ]
  set_list = [{ name = "allowed.hosts", value = ["a", "b"] }]
}

resource "helm_release" "local" {
  count      = var.enabled ? 1 : 0
  name       = "teams"
  chart      = "${path.module}/../charts/teams"   # local path, no repository
  namespace  = "default"
  depends_on = [helm_release.prometheus]
}
# reference a counted release: helm_release.local[0].status
```

## v2 to v3 traps
- `kubernetes { }` block becomes `kubernetes = { }`. Same for `experiments = { manifest = true }`.
- `registry { }` blocks become `registries = [ { url, username, password } ]`.
- `set {}`, `set_list {}`, `set_sensitive {}` blocks become `set = [ { name, value, type? } ]`. A list needs commas between objects. The old repeated blocks no longer parse.
- `set_list.value` is a list of strings. `set_sensitive.value` is sensitive.
- Escape dots in keys: `prometheus\\.io/port`. Use `type = "string"` to force string values.
- v3 adds `set_wo`, `set_wo_revision` (write-only), `take_ownership`, `upgrade_install`.
- Not found in the docs: any explicit `count` example for helm_release. Standard Terraform behavior applies.
- Registry docs page for the 3.3.0 provider index was not scraped. The same text came from GitHub at tag v3.3.0.
