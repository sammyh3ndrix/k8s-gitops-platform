# k8s-gitops-platform

A local GitOps platform built with **Terraform + Kubernetes (kind) + Helm + Argo CD + Prometheus/Grafana**.

Terraform creates the cluster and installs Argo CD. After that, **Git is the source of truth**: Argo CD installs
the monitoring stack, the metrics server and the demo app in `dev` and `prod`, and redeploys whenever you push.

```
                    git push
  you ───────────────────────────────►  GitHub repo  ◄──── CI bumps image tag
                                            │
                                            │ watches gitops/apps
                                            ▼
  terraform apply ──► kind cluster ──► Argo CD ──► kube-prometheus-stack (Prometheus, Grafana, Alertmanager)
                                            ├──► metrics-server
                                            ├──► monitoring-config (alert rules + dashboards)
                                            ├──► demo-api  (namespace demo-dev)
                                            └──► demo-api  (namespace demo-prod, HPA)
```

## Repo layout

| Path | What it is |
|---|---|
| `app/` | `demo-api`: a small Python service exposing `/metrics` (request count, latency histogram) |
| `charts/demo-api/` | Helm chart: Deployment, Service, ServiceMonitor, HPA |
| `infra/` | Terraform: kind cluster, Argo CD, root "app of apps" |
| `gitops/apps/` | Argo CD `Application`s, one per component |
| `gitops/envs/{dev,prod}/` | Per-environment Helm values (image tag, replicas, autoscaling) |
| `monitoring/` | PrometheusRules (recording rules + alerts) and Grafana dashboards as code |
| `.github/workflows/ci.yaml` | Lint → build image → push to GHCR → bump dev tag in Git |

## Prerequisites (Windows)

Docker Desktop must be running. Then install:

```powershell
winget install Hashicorp.Terraform Helm.Helm Kubernetes.kind Kubernetes.kubectl
```

Give Docker Desktop at least **4 CPUs / 6 GB RAM** (Settings → Resources): the monitoring stack is the heavy part.

## Quick start

**1. Push this folder to your own GitHub repo** (public is simplest, since Argo CD then needs no credentials).

```powershell
git init; git add .; git commit -m "Initial scaffold"
git branch -M main
git remote add origin https://github.com/<you>/k8s-gitops-platform.git
```

**2. Point the manifests at your repo, then commit and push.**

```powershell
.\scripts\set-repo-url.ps1 -RepoUrl https://github.com/<you>/k8s-gitops-platform.git
git commit -am "Point Argo CD at my repo"; git push -u origin main
```

**3. Build the app image and create the cluster.**

```powershell
docker build -t demo-api:0.1.0 app
cd infra
terraform init
terraform apply
kind load docker-image demo-api:0.1.0 --name gitops-lab
```

`terraform apply` takes about 3–5 minutes. The `kind load` step copies your local image into the cluster nodes. After
CI is set up (below), images come from GHCR instead.

**4. Watch Argo CD sync everything.**

```powershell
kubectl get applications -n argocd -w
```

All apps should reach `Synced` / `Healthy` within a few minutes. If the demo-api pods started before the image was
loaded, delete them once: `kubectl delete pod -n demo-dev --all; kubectl delete pod -n demo-prod --all`.

## Open the UIs

| UI | Command | URL | Login |
|---|---|---|---|
| Argo CD | `kubectl -n argocd port-forward svc/argocd-server 8080:80` | http://localhost:8080 | `admin` / see below |
| Grafana | `kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80` | http://localhost:3000 | `admin` / `admin` |
| Prometheus | `kubectl -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090` | http://localhost:9090 | – |
| Alertmanager | `kubectl -n monitoring port-forward svc/kube-prometheus-stack-alertmanager 9093` | http://localhost:9093 | – |

Argo CD admin password:

```powershell
[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String((kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}")))
```

In Grafana, open **Dashboards → demo-api / Golden signals**.

## Things to try

**Generate traffic** (fills the dashboard):

```powershell
kubectl run load -n demo-dev --image=curlimages/curl --restart=Never -- sh -c "while true; do curl -s demo-api/work > /dev/null; done"
```

Stop it with `kubectl delete pod load -n demo-dev`.

**Trigger an alert through GitOps:** set `ERROR_RATE: "0.3"` in `gitops/envs/dev/values.yaml`, commit, and push.
Argo CD rolls it out. About 5 minutes later, `DemoApiHighErrorRate` fires in Prometheus → Alerts and in Alertmanager.
Revert the commit to resolve it.

**See self-healing:** `kubectl scale deploy demo-api -n demo-dev --replicas=5`. Argo CD sees the drift from Git and
scales it back.

**See autoscaling (prod):** run the load pod in `demo-prod` with several copies and watch `kubectl get hpa -n demo-prod -w`.

**Promote to prod:** copy the `image` block from `gitops/envs/dev/values.yaml` to `gitops/envs/prod/values.yaml` in a PR.

## CI/CD (GitHub Actions)

On every push to `main` that changes `app/`, the workflow:

1. lints the Helm chart, the monitoring kustomization and the Terraform
2. builds and pushes `ghcr.io/<you>/demo-api:sha-<commit>`
3. commits the new tag to `gitops/envs/dev/values.yaml`, which Argo CD then deploys

One-time setup: the first build creates the `demo-api` package on GitHub. Open it (your profile → Packages →
demo-api → Package settings) and set visibility to **Public** so the cluster can pull without a secret.

## Tear down

```powershell
cd infra
terraform destroy
```

## Ideas for next steps

- **Canary releases:** add Argo Rollouts and gate promotion on a Prometheus error-rate query
- **Alert routing:** send Alertmanager notifications to Slack or Discord
- **Ingress:** add ingress-nginx with kind `extraPortMappings` instead of port-forwarding
- **Secrets:** use Sealed Secrets or External Secrets instead of the hard-coded Grafana password
- **Cloud:** swap `kind_cluster` in `infra/main.tf` for an EKS/GKE/AKS module, and keep everything else the same
- **Policy:** use Kyverno to enforce non-root containers and resource limits
