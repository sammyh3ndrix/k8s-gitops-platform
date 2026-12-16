variable "kubeconfig" {
  description = "Kubeconfig for the lab cluster. Its API is only reachable through an SSH tunnel; see README.md."
  type        = string
  default     = "~/.kube/linux-lab"
}

variable "gitops_repo_url" {
  description = "Git repo Argo CD watches"
  type        = string
  default     = "https://github.com/sammyh3ndrix/k8s-gitops-platform.git"
}

variable "gitops_revision" {
  description = "Branch, tag or commit Argo CD tracks"
  type        = string
  default     = "main"
}
