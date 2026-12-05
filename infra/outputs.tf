output "kubeconfig_path" {
  description = "Kubeconfig written by kind (also merged into ~/.kube/config)"
  value       = kind_cluster.this.kubeconfig_path
}

output "kube_context" {
  value = "kind-${var.cluster_name}"
}

output "next_steps" {
  value = <<-EOT
    Argo CD UI:   kubectl -n argocd port-forward svc/argocd-server 8080:80  -> http://localhost:8080
    Admin pass:   kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}"  (base64-decode it)
    Grafana:      kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80  -> http://localhost:3000
  EOT
}
