# Chapter 09: Goldilocks writes one VPA object in mode Off for every workload
# and shows the requests next to the recommendations on one page.

variable "goldilocks_chart_version" {
  description = "Version of the goldilocks chart."
  type        = string
  default     = "11.3.2"
}

resource "helm_release" "goldilocks" {
  count      = var.chapter >= 9 ? 1 : 0
  name       = "goldilocks"
  repository = "https://charts.fairwinds.com/stable"
  chart      = "goldilocks"
  version    = var.goldilocks_chart_version
  namespace  = "goldilocks"
  # The chart does not create its namespace.
  create_namespace = true
  values           = [file("${path.module}/3-optimization/09-goldilocks/values.yaml")]
  timeout          = 300
  # Goldilocks needs the VPA CRD and the recommender of chapter 08.
  depends_on = [helm_release.vpa]
}
