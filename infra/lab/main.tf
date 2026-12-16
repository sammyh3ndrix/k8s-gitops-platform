# Argo CD on the Linux lab's k3s cluster. k3s itself comes from install-k3s.sh.
# Terraform installs only this; Argo CD installs everything in gitops/lab.

resource "helm_release" "argocd" {
  name             = "argocd"
  namespace        = "argocd"
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = "10.20.12"
  wait             = true
  timeout          = 900

  values = [yamlencode({
    configs = {
      params = {
        # Plain HTTP: only reachable from this PC, through VirtualBox's port forward.
        "server.insecure" = true
      }
    }
    server = {
      ingress = {
        enabled          = true
        ingressClassName = "traefik"
        hostname         = "argocd.localhost"
      }
    }
    # Light footprint for a small VM
    dex           = { enabled = false }
    notifications = { enabled = false }
  })]
}

resource "helm_release" "root_app" {
  name       = "root-app"
  namespace  = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = "2.0.10"

  values = [yamlencode({
    applications = {
      root = {
        namespace  = "argocd"
        project    = "default"
        finalizers = ["resources-finalizer.argocd.argoproj.io"]
        source = {
          repoURL        = var.gitops_repo_url
          targetRevision = var.gitops_revision
          path           = "gitops/lab"
        }
        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = "argocd"
        }
        # Image Updater records the current staging image on each Application.
        # Without this, self-healing would undo it.
        ignoreDifferences = [{
          group        = "argoproj.io"
          kind         = "Application"
          jsonPointers = ["/spec/source/helm/parameters"]
        }]
        syncPolicy = {
          automated = {
            prune    = true
            selfHeal = true
          }
          syncOptions = [
            "RespectIgnoreDifferences=true",
            "SkipDryRunOnMissingResource=true",
          ]
          retry = {
            limit = 10
            backoff = {
              duration    = "15s"
              factor      = 2
              maxDuration = "5m"
            }
          }
        }
      }
    }
  })]

  depends_on = [helm_release.argocd]
}
