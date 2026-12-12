# Chapter 13: a policy is a rule at the door. A pod with no team label or no request does not get in.
# Kyverno runs the rule. Audit lets the pod in and writes a report. Deny refuses the pod.

variable "kyverno_chart_version" {
  description = "Version of the kyverno chart (app v1.20.0)."
  type        = string
  default     = "3.10.0"
}

variable "policy_action" {
  description = "What the two policies do with a pod that breaks them: Audit or Deny."
  type        = string
  default     = "Audit"

  validation {
    condition     = contains(["Audit", "Deny"], var.policy_action)
    error_message = "policy_action must be Audit or Deny."
  }
}

variable "orphan_team" {
  description = "Team label and requests of the workload orphan. Empty: it has neither."
  type        = string
  default     = ""

  validation {
    condition     = contains(["", "checkout", "search", "data", "platform"], var.orphan_team)
    error_message = "orphan_team must be empty or one of checkout, search, data, platform."
  }
}

resource "helm_release" "kyverno" {
  count      = var.chapter >= 13 ? 1 : 0
  name       = "kyverno"
  repository = "https://kyverno.github.io/kyverno/"
  chart      = "kyverno"
  version    = var.kyverno_chart_version
  namespace  = "kyverno"
  # The chart does not create its namespace.
  create_namespace = true
  values           = [file("${path.module}/3-optimization/13-policy/values.yaml")]
  timeout          = 600
}

# A custom resource never goes in the release of its CRD (C9). depends_on also makes
# Terraform remove the policies before Kyverno at a lower chapter, and the chart's
# pre-delete hook then removes its webhooks, so no pod is blocked.
resource "helm_release" "policy_objects" {
  count            = var.chapter >= 13 ? 1 : 0
  name             = "policy-objects"
  chart            = "${path.module}/3-optimization/13-policy/chart"
  namespace        = "policy-demo"
  create_namespace = true
  depends_on       = [helm_release.kyverno]

  values = [yamlencode({
    action     = var.policy_action
    orphanTeam = var.orphan_team
  })]
}
