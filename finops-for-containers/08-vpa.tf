# Chapter 08: the VPA recommender reads usage from the metrics API (chapter 07)
# and writes a recommended request into the status of a VerticalPodAutoscaler object.

variable "vpa_chart_version" {
  description = "Version of the vertical-pod-autoscaler chart."
  type        = string
  default     = "0.18.0"
}

resource "helm_release" "vpa" {
  count      = var.chapter >= 8 ? 1 : 0
  name       = "vpa"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "vertical-pod-autoscaler"
  version    = var.vpa_chart_version
  namespace  = "vpa"
  # The chart does not create its namespace.
  create_namespace = true
  values           = [file("${path.module}/3-optimization/08-vpa/values.yaml")]
  timeout          = 300
}

# A custom resource never goes in the release of its CRD (C9). depends_on also makes
# Terraform remove this release before the CRDs at a lower chapter.
resource "helm_release" "vpa_objects" {
  count     = var.chapter >= 8 ? 1 : 0
  name      = "vpa-objects"
  chart     = "${path.module}/3-optimization/08-vpa/chart"
  namespace = "checkout"
  # teams owns the namespace checkout: keep this release inside its lifetime.
  depends_on = [helm_release.vpa, helm_release.teams]
}
