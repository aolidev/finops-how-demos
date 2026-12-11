# Chapter 02: four team workloads. The chart is the local one of the
# container-cost-allocation lab, which this tutorial only reads.

resource "helm_release" "teams" {
  count     = var.chapter >= 2 ? 1 : 0
  name      = "teams"
  chart     = "${path.module}/../container-cost-allocation/charts/teams"
  namespace = "default"
}
