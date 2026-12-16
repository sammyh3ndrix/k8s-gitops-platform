# Linux lab (staging)

k3s on the Linux lab VM, with Argo CD deploying everything in `gitops/lab`.

| What | Address on the PC |
|---|---|
| Portfolio | http://portfolio.localhost:8088 |
| Argo CD | http://argocd.localhost:8088 |

## Set up from scratch

1. Copy `install-k3s.sh` to the VM and run `sudo bash install-k3s.sh`.
2. Forward the PC's port 8088 (this PC only) to the cluster's router:

       VBoxManage controlvm "Linux Eng Training" natpf1 "staging,tcp,127.0.0.1,8088,,30080"

3. Save the VM's `~/.kube/config` on the PC as `~/.kube/linux-lab`. It gives full control of the cluster, so keep it private.
4. Open a tunnel to the cluster's API and leave it running:

       ssh -N -L 127.0.0.1:6443:127.0.0.1:6443 -p 2222 sammy@localhost

5. In this folder, run `terraform init` and `terraform apply`.

## Add a project

1. In the project's repo: a `Dockerfile` that listens on 8080 as a non-root user, and CI that pushes
   `ghcr.io/sammyh3ndrix/<name>:staging` when the `staging` branch changes.
2. Here: copy `gitops/lab/portfolio-staging.yaml` and change the names, image and host.

Pushing to the project's `staging` branch then updates the lab within a few minutes.
