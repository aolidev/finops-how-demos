# Chapter 04: OpenCost turns requests and usage into cost.
# The scrape job that Prometheus needs is in 2-allocation/04-opencost/prometheus-values.yaml.

variable "opencost_chart_version" {
  description = "Version of the opencost chart."
  type        = string
  default     = "2.5.34"
}

resource "helm_release" "opencost" {
  count            = var.chapter >= 4 ? 1 : 0
  name             = "opencost"
  repository       = "https://opencost.github.io/opencost-helm-chart"
  chart            = "opencost"
  version          = var.opencost_chart_version
  namespace        = "opencost"
  create_namespace = true
  values           = [file("${path.module}/2-allocation/04-opencost/values.yaml")]
  timeout          = 600
  depends_on       = [helm_release.prometheus]
}
