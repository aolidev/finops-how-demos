# Chapter 16: cost settings live in git. A change by hand is drift, and Argo CD puts the git value back.
# Argo CD owns one workload here: reports in the namespace platform.

variable "argocd_chart_version" {
  description = "Version of the argo-cd chart (app v3.6.6)."
  type        = string
  default     = "10.20.9"
}

variable "gitops_repo_url" {
  description = "Public git repository that Argo CD reads. Use your fork to change the request in git."
  type        = string
  default     = "https://github.com/aolidev/finops-how-demos.git"
}

variable "gitops_revision" {
  description = "Branch or tag that Argo CD reads. Argo CD reads only what is pushed."
  type        = string
  default     = "main"
}

# A release with create_namespace leaves its namespace behind on destroy. A chart that holds the
# Namespace removes it, after the argocd release is gone (depends_on).
resource "helm_release" "argocd_namespace" {
  count     = var.chapter >= 16 ? 1 : 0
  name      = "argocd-namespace"
  chart     = "${path.module}/3-optimization/16-gitops/namespace"
  namespace = "default"
}

resource "helm_release" "argocd" {
  count      = var.chapter >= 16 ? 1 : 0
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = var.argocd_chart_version
  namespace  = "argocd"
  values     = [file("${path.module}/3-optimization/16-gitops/values.yaml")]
  timeout    = 600
  depends_on = [helm_release.argocd_namespace]
}

# The Application kind comes from the CRDs of the argocd release (C9). depends_on also makes
# Terraform remove the Application first at a lower chapter, so its finalizer runs while Argo CD is still up.
# The chart needs the teams release for the namespace platform.
resource "helm_release" "gitops_objects" {
  count      = var.chapter >= 16 ? 1 : 0
  name       = "gitops-objects"
  chart      = "${path.module}/3-optimization/16-gitops/chart"
  namespace  = "argocd"
  depends_on = [helm_release.argocd, helm_release.teams]

  values = [yamlencode({
    repoURL  = var.gitops_repo_url
    revision = var.gitops_revision
  })]
}
