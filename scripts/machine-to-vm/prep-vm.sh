#!/bin/bash
# On pve: gives the unpacked system its network settings as VM 100, and stops false alarms about hardware a VM doesn't have.
set -euo pipefail
. /root/move/vm-disk.sh # It sets m, the folder that the disk is mounted on.
: "${m:?}"
vm_mount; trap vm_umount EXIT
mac=$(qm config 100 | sed -n 's/^net0: virtio=\([^,]*\),.*/\1/p' | tr A-Z a-z)
cat > $m/etc/netplan/00-installer-config.yaml <<EON
# Virtual machine 100 on the T630. The address is fixed here, so it does not depend on the modem's reservation.
network:
  version: 2
  ethernets:
    enp0s31f6:
      match:
        macaddress: "$mac"
      set-name: "enp0s31f6"
      dhcp4: false
      addresses: [192.168.0.110/24]
      routes:
        - to: default
          via: 192.168.0.1
EON
chmod 600 $m/etc/netplan/00-installer-config.yaml
h=$m/usr/local/lib/vaultserver/dell-health.sh
[ "$(grep -cE '^check_(cpu|drive)$' $h)" = 2 ]
sed -i -e 's/^check_cpu$/# A virtual machine has no temperature or drive health of its own. The machine it runs on has.\nif ! systemd-detect-virt --quiet --vm; then check_cpu; check_drive; fi/' -e '/^check_drive$/d' $h
bash -n $h; sed -n '/^check_disks$/,/^check_units$/p' $h
grep -nE "Condition" $m/usr/lib/systemd/system/smartmontools.service $m/usr/lib/systemd/system/thermald.service || true
