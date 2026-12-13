# Chapter 11: KEDA scales a workload on a number from outside the pod, and down to zero.
# The queue is simulated: one pod of the Deployment `queue` stands for one waiting message.

variable "keda_chart_version" {
  description = "Version of the keda chart."
  type        = string
  default     = "2.21.1"
}

resource "helm_release" "keda" {
  count      = var.chapter >= 11 ? 1 : 0
  name       = "keda"
  repository = "https://kedacore.github.io/charts"
  chart      = "keda"
  version    = var.keda_chart_version
  namespace  = "keda"
  # The chart does not create its namespace.
  create_namespace = true
  values           = [file("${path.module}/3-optimization/11-keda/values.yaml")]
  timeout          = 300
}

# A custom resource never goes in the release of its CRD (C9). depends_on also makes
# Terraform remove the ScaledObject before KEDA at a lower chapter, so no finalizer blocks.
resource "helm_release" "keda_demo" {
  count            = var.chapter >= 11 ? 1 : 0
  name             = "keda-demo"
  chart            = "${path.module}/3-optimization/11-keda/chart"
  namespace        = "keda-demo"
  create_namespace = true
  depends_on       = [helm_release.keda]
}
