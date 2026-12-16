#!/usr/bin/env bash
# Install k3s on the Linux lab VM (staging cluster).
# Run on the VM:  sudo bash install-k3s.sh
#
# - Traefik and servicelb are off: nginx on the host keeps ports 80/443.
# - Bundled metrics-server is off: Argo CD installs it (gitops/apps).
# - The Kubernetes API (6443) is NOT opened in ufw; reach it over SSH.
set -euo pipefail

K3S_VERSION="v1.37.3+k3s1"
INSTALLER_SHA256="ed01f89fd977bf20ac1516bbebf8370bf3ddbaa55dac8aba610956a4c78cc00b"
INSTALLER_URL="https://raw.githubusercontent.com/k3s-io/k3s/${K3S_VERSION/+/%2B}/install.sh"
POD_CIDR="10.42.0.0/16"
SERVICE_CIDR="10.43.0.0/16"

if [[ $EUID -ne 0 || -z "${SUDO_USER:-}" || "$SUDO_USER" == root ]]; then
  echo "Run this with sudo from your normal user: sudo bash $0" >&2
  exit 1
fi

http_status() {
  curl -s -o /dev/null -m 5 -w '%{http_code}' http://127.0.0.1/ || true
}
before="$(http_status)"

echo "==> 1/5 Writing k3s config"
install -d -m 755 /etc/rancher/k3s
cat > /etc/rancher/k3s/config.yaml <<CONF
disable:
  - traefik
  - servicelb
  - metrics-server
cluster-cidr: ${POD_CIDR}
service-cidr: ${SERVICE_CIDR}
write-kubeconfig-mode: "0600"
CONF

echo "==> 2/5 Allowing the cluster's internal networks through ufw"
ufw allow from "$POD_CIDR" to any comment 'k3s pods'
ufw allow from "$SERVICE_CIDR" to any comment 'k3s services'

echo "==> 3/5 Installing k3s ${K3S_VERSION}"
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
curl -fsSL "$INSTALLER_URL" -o "$tmp"
echo "${INSTALLER_SHA256}  ${tmp}" | sha256sum -c - >/dev/null
INSTALL_K3S_VERSION="$K3S_VERSION" sh "$tmp"

echo "==> 4/5 Giving ${SUDO_USER} kubectl access"
user_home="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
user_group="$(id -gn "$SUDO_USER")"
install -d -m 700 -o "$SUDO_USER" -g "$user_group" "$user_home/.kube"
if [[ -f "$user_home/.kube/config" ]]; then
  cp -p "$user_home/.kube/config" "$user_home/.kube/config.bak.$(date +%s)"
fi
install -m 600 -o "$SUDO_USER" -g "$user_group" /etc/rancher/k3s/k3s.yaml "$user_home/.kube/config"
# k3s's kubectl reads the root-only file unless KUBECONFIG is set.
# shellcheck disable=SC2016 # $HOME must expand at login, not now
line='export KUBECONFIG="$HOME/.kube/config"'
grep -qxF "$line" "$user_home/.profile" 2>/dev/null || echo "$line" >> "$user_home/.profile"
chown "$SUDO_USER:$user_group" "$user_home/.profile"

echo "==> 5/5 Checking"
for _ in $(seq 1 60); do
  [[ -n "$(k3s kubectl get nodes --no-headers 2>/dev/null)" ]] && break
  sleep 2
done
k3s kubectl wait --for=condition=Ready node --all --timeout=180s
for _ in $(seq 1 60); do
  k3s kubectl -n kube-system get deploy coredns >/dev/null 2>&1 && break
  sleep 2
done
k3s kubectl -n kube-system rollout status deploy/coredns --timeout=180s
k3s kubectl get nodes

after="$(http_status)"
echo "nginx on port 80: HTTP ${before} before, HTTP ${after} after"
if [[ "$before" != "$after" ]]; then
  echo "WARNING: port 80 answers differently now; check nginx and the RBAC API." >&2
  exit 1
fi
echo "Done. Log out and back in, then try: kubectl get nodes"
