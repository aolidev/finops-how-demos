output "kubeconfig_path" {
  description = "Kubeconfig file for kubectl."
  value       = kind_cluster.lab.kubeconfig_path
}
