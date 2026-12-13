# Chapter 01: a local Kubernetes cluster. kind runs the node as a Docker
# container. The cluster has no count: every chapter needs it.

resource "kind_cluster" "lab" {
  name           = var.cluster_name
  node_image     = "kindest/node:${var.kubernetes_version}"
  wait_for_ready = true
}

locals {
  cluster = {
    host                   = kind_cluster.lab.endpoint
    client_certificate     = kind_cluster.lab.client_certificate
    client_key             = kind_cluster.lab.client_key
    cluster_ca_certificate = kind_cluster.lab.cluster_ca_certificate
  }
}

provider "helm" {
  kubernetes = local.cluster
}
