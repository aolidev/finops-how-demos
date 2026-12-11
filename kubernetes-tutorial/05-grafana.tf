# Chapter 05: Grafana shows the cost of each team on a page that the team opens.
# The dashboard JSON is a file next to the values. yamlencode puts it into the chart
# values as an inline `json:` string, because `file:` in the chart reads from the chart folder.

variable "grafana_chart_version" {
  description = "Version of the grafana-community/grafana chart (Grafana 13.4.0)."
  type        = string
  default     = "15.0.0"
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
    file("${path.module}/05-grafana/values.yaml"),
    yamlencode({ dashboards = { default = { finops-showback = { json = file("${path.module}/05-grafana/dashboard.json") } } } }),
  ]
  timeout    = 600
  depends_on = [helm_release.opencost]
}
