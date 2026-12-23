# Linux lab (staging)

k3s on the Linux lab VM (Hyper-V), with Argo CD deploying everything in `gitops/lab`.

| What | Address on the PC |
|---|---|
| Portfolio | http://portfolio.localhost:8088 |
| Argo CD | http://argocd.localhost:8088 |

## Set up from scratch

1. Copy `install-k3s.sh` to the VM and run `sudo bash install-k3s.sh`.
2. Make sure the PC's port 8088 reaches the cluster's router. `hyperv/3-create-vm.ps1` sets this up,
   along with port 2222 for SSH. Both work from this PC only.
3. Save the VM's `~/.kube/config` on the PC as `~/.kube/linux-lab`. It gives full control of the cluster, so keep it private.
4. Open a tunnel to the cluster's API and leave it running:

       ssh -N -L 127.0.0.1:6443:127.0.0.1:6443 -p 2222 sammy@localhost

5. In this folder, run `terraform init` and `terraform apply`.

## Move the VM from VirtualBox to Hyper-V

VirtualBox runs slowly and freezes when Hyper-V is on, and Docker Desktop turns it on. The scripts are in `hyperv/`.
Run the `.ps1` ones as administrator; they log to `C:\ProgramData\linux-lab-hyperv.log`.

1. Take a VirtualBox snapshot. In the VM, run `sudo bash 1-prepare-linux.sh`, then shut it down.
   This adds the network settings and the Hyper-V drivers. Without the drivers, the VM can't find its disk and won't boot.
2. Copy both disks to `%USERPROFILE%\Hyper-V\Linux Lab`. For each one, use the disk's current UUID from
   `VBoxManage showvminfo "Linux Eng Training"`:

       VBoxManage clonemedium disk <system disk UUID> "$env:USERPROFILE\Hyper-V\Linux Lab\system.vhd" --format VHD
       VBoxManage clonemedium disk <second disk UUID> "$env:USERPROFILE\Hyper-V\Linux Lab\attach.vhd" --format VHD

3. Run `2-enable-hyperv.ps1`, then restart the PC.
4. Run `3-create-vm.ps1`. It creates the VM "Linux Lab" at 192.168.77.2, sets up the ports and starts it.

Keep the VirtualBox VM as a backup, but never run both at once.
If the new VM doesn't answer, open its screen in Hyper-V Manager to see where the boot stopped.

## Add a project

1. In the project's repo: a `Dockerfile` that listens on 8080 as a non-root user, and CI that pushes
   `ghcr.io/sammyh3ndrix/<name>:staging` when the `staging` branch changes.
2. Here: copy `gitops/lab/portfolio-staging.yaml` and change the names, image and host.

Pushing to the project's `staging` branch then updates the lab within a few minutes.
