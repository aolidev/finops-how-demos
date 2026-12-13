# Chapter 12: KWOK pretends to be the kubelet of nodes that do not exist.
# A node is the unit that you pay for, and here you add and remove one by hand.

variable "fake_nodes" {
  description = "How many fake nodes of 4 vCPU to add. 0 removes them."
  type        = number
  default     = 1

  validation {
    condition     = var.fake_nodes == floor(var.fake_nodes) && var.fake_nodes >= 0 && var.fake_nodes <= 3
    error_message = "fake_nodes must be a whole number from 0 to 3."
  }
}

variable "kwok_chart_version" {
  description = "Version of the kwok chart."
  type        = string
  default     = "0.3.0"
}

variable "kwok_stage_fast_chart_version" {
  description = "Version of the stage-fast chart."
  type        = string
  default     = "0.3.0"
}

resource "helm_release" "kwok" {
  count      = var.chapter >= 12 ? 1 : 0
  name       = "kwok"
  repository = "https://kwok.sigs.k8s.io/charts/"
  chart      = "kwok"
  version    = var.kwok_chart_version
  namespace  = "kube-system"
  values     = [file("${path.module}/3-optimization/12-nodes/values.yaml")]
  timeout    = 300
}

# Without the stages, a fake node never turns Ready and a fake pod never runs.
resource "helm_release" "kwok_stage_fast" {
  count      = var.chapter >= 12 ? 1 : 0
  name       = "kwok-stage-fast"
  repository = "https://kwok.sigs.k8s.io/charts/"
  chart      = "stage-fast"
  version    = var.kwok_stage_fast_chart_version
  namespace  = "kube-system"
  timeout    = 300
  depends_on = [helm_release.kwok]
}

resource "helm_release" "fake_nodes" {
  count      = var.chapter >= 12 ? 1 : 0
  name       = "fake-nodes"
  chart      = "${path.module}/3-optimization/12-nodes/chart"
  namespace  = "default"
  timeout    = 300
  depends_on = [helm_release.kwok_stage_fast]

  set = [{
    name  = "count"
    value = var.fake_nodes
  }]
}
