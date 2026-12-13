# Chapter 02: four team workloads. The chart is the local one of the
# lab in 2-allocation/lab, which the chapters only read.

resource "helm_release" "teams" {
  count     = var.chapter >= 2 ? 1 : 0
  name      = "teams"
  chart     = "${path.module}/2-allocation/lab/charts/teams"
  namespace = "default"
}
