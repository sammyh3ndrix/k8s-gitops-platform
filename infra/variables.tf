variable "cluster_name" {
  description = "Name of the local kind cluster"
  type        = string
  default     = "gitops-lab"
}

variable "worker_count" {
  description = "Number of kind worker nodes"
  type        = number
  default     = 2
}

variable "gitops_repo_url" {
  description = "HTTPS URL of the Git repo Argo CD watches (your fork/push of this project)"
  type        = string
}

variable "gitops_revision" {
  description = "Branch, tag or commit Argo CD tracks"
  type        = string
  default     = "main"
}

variable "argocd_chart_version" {
  description = "argo-cd Helm chart version (https://artifacthub.io/packages/helm/argo/argo-cd)"
  type        = string
  default     = "7.7.0"
}

variable "argocd_apps_chart_version" {
  description = "argocd-apps Helm chart version (https://artifacthub.io/packages/helm/argo/argocd-apps)"
  type        = string
  default     = "2.0.2"
}
