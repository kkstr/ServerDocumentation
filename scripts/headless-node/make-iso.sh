#!/bin/bash
# On pve: builds the unattended installer for a node from /root/pve2/pve.iso. Needs proxmox-auto-install-assistant and xorriso.
set -euo pipefail; umask 077; cd /root/pve2
key=$(grep 'main-pc$' /root/.ssh/authorized_keys | head -1); [ -n "$key" ]
hash=$(openssl rand -base64 48 | openssl passwd -6 -stdin)   # nobody knows this password; k sets a real one later
cat > answer.toml <<EOA
[global]
keyboard = "en-us"
country = "au"
fqdn = "pve2.mymodem"
mailto = "root@pve2.mymodem"
timezone = "$(timedatectl show -p Timezone --value)"
root-password-hashed = "$hash"
root-ssh-keys = ["$key"]
reboot-mode = "power-off"

[network]
source = "from-answer"
cidr = "192.168.0.11/24"
gateway = "192.168.0.1"
dns = "9.9.9.9"
filter.ID_NET_NAME_MAC = "*6c3c8c37a6f1"

[disk-setup]
filesystem = "ext4"
disk-list = ["nvme0n1"]
EOA
proxmox-auto-install-assistant validate-answer answer.toml | tail -2
# VLAN 999: the installer always asks for an address first. Untagged, the modem would give it one that is in use.
rm -f pve2-auto-vlan.iso; proxmox-auto-install-assistant prepare-iso pve.iso --fetch-from iso --answer-file answer.toml --vlan-id 999 --output pve2-auto-vlan.iso 2>&1 | tail -2
sha256sum pve2-auto-vlan.iso   # goes in optiplex-to-node.sh, as sum=
