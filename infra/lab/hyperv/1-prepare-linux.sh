#!/usr/bin/env bash
# Run on the VM before moving it from VirtualBox to Hyper-V:
#   sudo bash 1-prepare-linux.sh
# Adds network settings that only apply to a Hyper-V network card, and puts the
# Hyper-V drivers in the startup image, so the VM boots in both VirtualBox and
# Hyper-V. Changes nothing that is running now.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Run this with sudo." >&2; exit 1; }

file=/etc/netplan/60-hyperv.yaml
cat > "$file" <<'CONF'
network:
  version: 2
  ethernets:
    enp0s3: # the VirtualBox card; don't wait for it at boot when it's missing
      optional: true
    hyperv:
      match:
        driver: hv_netvsc
      addresses: [192.168.77.2/24]
      routes:
        - to: default
          via: 192.168.77.1
      nameservers:
        addresses: [1.1.1.1, 8.8.8.8]
CONF
chmod 600 "$file"
# Checks the syntax only; nothing is applied until the next boot.
if ! netplan generate; then
  rm -f "$file"
  echo "The network settings were not valid, so they were removed." >&2
  exit 1
fi

# Ubuntu builds the startup image for the hardware it sees now. Without these
# drivers the VM can't find its own disk in Hyper-V and stops during boot.
echo 'add_drivers+=" hv_vmbus hv_storvsc hv_netvsc hv_utils "' > /etc/dracut.conf.d/90-hyperv.conf
files=$(mktemp)
for kernel in /boot/vmlinuz-*; do
  kernel=${kernel#/boot/vmlinuz-}
  image=/boot/initrd.img-$kernel
  dracut --quiet --force --no-hostonly "$image.new" "$kernel"
  lsinitrd "$image.new" > "$files"
  if ! grep -q hv_storvsc "$files"; then
    rm -f "$image.new" "$files"
    echo "The Hyper-V disk driver is missing from the image for $kernel." >&2
    exit 1
  fi
  mv "$image.new" "$image"
done
rm -f "$files"

sync
echo "Done. The VM is ready to be shut down and copied."
