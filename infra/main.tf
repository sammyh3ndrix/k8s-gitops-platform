# ---------------------------------------------------------------------------
# 1. Local Kubernetes cluster (kind = Kubernetes-in-Docker)
#    Swap this resource for an EKS/GKE/AKS module later; everything below
#    only depends on the cluster's endpoint and credentials.
# ---------------------------------------------------------------------------
resource "kind_cluster" "this" {
  name           = var.cluster_name
  wait_for_ready = true

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    node {
      role = "control-plane"
    }

    dynamic "node" {
      for_each = range(var.worker_count)
      content {
        role = "worker"
      }
    }
  }
}

# ---------------------------------------------------------------------------
# 2. Argo CD. Terraform installs only this; Argo CD installs everything else.
# ---------------------------------------------------------------------------
resource "helm_release" "argocd" {
  name             = "argocd"
  namespace        = "argocd"
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argocd_chart_version
  wait             = true
  timeout          = 600

  values = [yamlencode({
    configs = {
      params = {
        # TLS is terminated by `kubectl port-forward` locally; keeps the UI simple.
        "server.insecure" = true
      }
    }
    # Light footprint for a laptop
    dex = { enabled = false }
  })]
}

# ---------------------------------------------------------------------------
# 3. Root "app of apps". Points Argo CD at gitops/apps in your repo.
#    Uses the argocd-apps chart so Terraform doesn't need the Application
#    CRD to exist at plan time.
# ---------------------------------------------------------------------------
resource "helm_release" "root_app" {
  name       = "root-app"
  namespace  = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.argocd_apps_chart_version

  values = [yamlencode({
    applications = {
      root = {
        namespace  = "argocd"
        project    = "default"
        finalizers = ["resources-finalizer.argocd.argoproj.io"]
        source = {
          repoURL        = var.gitops_repo_url
          targetRevision = var.gitops_revision
          path           = "gitops/apps"
        }
        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = "argocd"
        }
        syncPolicy = {
          automated = {
            prune    = true
            selfHeal = true
          }
        }
      }
    }
  })]

  depends_on = [helm_release.argocd]
}
