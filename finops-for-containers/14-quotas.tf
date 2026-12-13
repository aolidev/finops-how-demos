# Chapter 14: a quota caps the requests of a team. Requests times price is the most that the team can cost.
# One local chart (C9). Nothing else is installed.

# depends_on: the four team namespaces come from the teams release (chapter 02).
resource "helm_release" "team_quotas" {
  count      = var.chapter >= 14 ? 1 : 0
  name       = "team-quotas"
  chart      = "${path.module}/3-optimization/14-quotas/chart"
  namespace  = "default"
  depends_on = [helm_release.teams]
}
