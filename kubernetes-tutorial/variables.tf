variable "chapter" {
  description = "Build chapters 1 to N. A lower number removes the later chapters."
  type        = number
  default     = 1

  # Raise the upper bound when a chapter is added.
  validation {
    condition     = var.chapter == floor(var.chapter) && var.chapter >= 1 && var.chapter <= 12
    error_message = "chapter must be a whole number from 1 to 12."
  }
}

variable "cluster_name" {
  description = "Name of the kind cluster."
  type        = string
  default     = "finops-tutorial"
}

variable "kubernetes_version" {
  description = "Tag of the kindest/node image."
  type        = string
  default     = "v1.37.0"
}
