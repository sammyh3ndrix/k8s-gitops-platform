terraform {
  required_version = ">= 1.6.0"

  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.17" # same as ../versions.tf
    }
  }
}

provider "helm" {
  kubernetes {
    config_path = pathexpand(var.kubeconfig)
  }
}
