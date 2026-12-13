# Chapter 07: metrics-server holds the last usage value of every pod and node
# and serves it as the resource metrics API.

variable "metrics_server_chart_version" {
  description = "Version of the metrics-server chart."
  type        = string
  default     = "3.14.0"
}

resource "helm_release" "metrics_server" {
  count      = var.chapter >= 7 ? 1 : 0
  name       = "metrics-server"
  repository = "https://kubernetes-sigs.github.io/metrics-server/"
  chart      = "metrics-server"
  version    = var.metrics_server_chart_version
  namespace  = "kube-system"
  values     = [file("${path.module}/3-optimization/07-metrics-server/values.yaml")]
  timeout    = 300
}
