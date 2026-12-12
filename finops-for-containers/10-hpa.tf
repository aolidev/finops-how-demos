# Chapter 10: an HPA adds replicas when CPU usage is above a share of the request.
# The load is simulated: a Deployment of wget loops that the check and the learner scale.

# A local chart (C9). HPA is part of Kubernetes, so no upstream chart is needed.
# depends_on: the HPA reads usage from the metrics API of chapter 07.
resource "helm_release" "hpa_demo" {
  count            = var.chapter >= 10 ? 1 : 0
  name             = "hpa-demo"
  chart            = "${path.module}/3-optimization/10-hpa/chart"
  namespace        = "hpa-demo"
  create_namespace = true
  depends_on       = [helm_release.metrics_server]
}
