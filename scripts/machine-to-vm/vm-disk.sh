# shellcheck shell=bash
# source on the T630: vm_mount / vm_umount, only while VM 100 is stopped
m=/mnt/move
vm_mount() { qm status 100 | grep -q stopped || return 1; loop=$(losetup -P -f --show /dev/pve/vm-100-disk-1); udevadm settle; vgchange -qay ubuntu-vg >/dev/null; udevadm settle; mount ${1:-} /dev/ubuntu-vg/ubuntu-lv $m; }
vm_umount() { cd /; umount -R $m; vgchange -qan ubuntu-vg >/dev/null; losetup -d "$loop"; sync; }
