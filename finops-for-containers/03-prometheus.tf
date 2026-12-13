# Chapter 03: Prometheus stores usage and requests as time series.

variable "prometheus_chart_version" {
  description = "Version of the prometheus-community/prometheus chart."
  type        = string
  default     = "30.0.0"
}

locals {
  # A chapter adds Prometheus settings in <section>/<NN-slug>/prometheus-values.yaml.
  # Files load in chapter order, up to var.chapter. A later file wins.
  prometheus_values = [
    for f in fileset(path.module, "*/[0-9][0-9]-*/prometheus-values.yaml") :
    file("${path.module}/${f}") if parseint(substr(basename(dirname(f)), 0, 2), 10) <= var.chapter
  ]
}

resource "helm_release" "prometheus" {
  count            = var.chapter >= 3 ? 1 : 0
  name             = "prometheus"
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "prometheus"
  version          = var.prometheus_chart_version
  namespace        = "prometheus-system"
  create_namespace = true
  values           = local.prometheus_values
  timeout          = 600
}
