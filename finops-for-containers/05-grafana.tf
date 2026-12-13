# Chapter 05: Grafana shows the cost of each team on a page that the team opens.
# Dashboard JSON files sit next to the values (2-allocation/05-grafana/dashboard.json, and one in each later chapter that adds a dashboard). yamlencode puts it into the chart
# values as an inline `json:` string, because `file:` in the chart reads from the chart folder.

variable "grafana_chart_version" {
  description = "Version of the grafana-community/grafana chart (Grafana 13.4.0)."
  type        = string
  default     = "15.0.0"
}

locals {
  # A chapter adds a dashboard in <section>/<NN-slug>/dashboard.json. Files load up to var.chapter.
  grafana_dashboards = {
    for f in fileset(path.module, "*/[0-9][0-9]-*/dashboard.json") :
    jsondecode(file("${path.module}/${f}")).uid => { json = file("${path.module}/${f}") }
    if parseint(substr(basename(dirname(f)), 0, 2), 10) <= var.chapter
  }
}

resource "helm_release" "grafana" {
  count            = var.chapter >= 5 ? 1 : 0
  name             = "grafana"
  repository       = "https://grafana-community.github.io/helm-charts"
  chart            = "grafana"
  version          = var.grafana_chart_version
  namespace        = "grafana"
  create_namespace = true
  values = [
    file("${path.module}/2-allocation/05-grafana/values.yaml"),
    yamlencode({ dashboards = { default = local.grafana_dashboards } }),
  ]
  timeout    = 600
  depends_on = [helm_release.opencost]
}
