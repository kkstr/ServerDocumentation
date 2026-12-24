#!/bin/bash
# On the T630: rebuild the OptiPlex's drive layout on VM 100's empty disk and unpack the files.
set -euo pipefail
export LC_ALL=C
d=/dev/pve/vm-100-disk-1; m=/mnt/move; p=/root/move
qm status 100 | grep -q stopped
[ -z "$(blkid -p "$d" || true)" ] || { echo "disk is not empty"; exit 1; }
! vgs ubuntu-vg >/dev/null 2>&1 || { echo "ubuntu-vg exists here already"; exit 1; }
loop=$(losetup -f --show "$d")
cleanup() { set +e; cd /; umount -R "$m" 2>/dev/null; vgchange -qan ubuntu-vg >/dev/null 2>&1; losetup -d "$loop"; sync; }
trap cleanup EXIT
grep -vE '^(device|last-lba):' "$p/partitions.txt" | sed 's#^/dev/nvme0n1p[0-9] : ##' | sfdisk -q "$loop"
partprobe "$loop" 2>/dev/null || partx -u "$loop"; udevadm settle
pvuuid=LgC35H-KZs0-pAZF-DajE-UQhL-cF4y-30WKKt
grep -q "$pvuuid" "$p/lvm.txt"
pvcreate -q -y --uuid "$pvuuid" --restorefile "$p/lvm.txt" "${loop}p3"
vgcfgrestore -q -f "$p/lvm.txt" ubuntu-vg
vgchange -q -ay ubuntu-vg
udevadm settle
mkfs.vfat -F32 -i E7B42D02 "${loop}p1" >/dev/null
mkfs.ext4 -q -O ^metadata_csum_seed,^orphan_file -U 42314765-80ed-4394-a5fb-f11a37193b9c "${loop}p2"
mkfs.ext4 -q -U 5aef00de-22a0-4960-a1dd-c257bb69b878 /dev/ubuntu-vg/ubuntu-lv
mkdir -p "$m"; mount /dev/ubuntu-vg/ubuntu-lv "$m"
mkdir -p "$m/boot"; mount "${loop}p2" "$m/boot"
mkdir -p "$m/boot/efi"; mount "${loop}p1" "$m/boot/efi"
rc=0
zstd -dc "$p/files.tar.zst" | tar -C "$m" -xp --numeric-owner --acls --selinux --xattrs --xattrs-include='*' 2>/tmp/untar.err || rc=$?
echo "untar rc=$rc, message lines: $(wc -l </tmp/untar.err)"; sed -E 's#: \./.*/#: .../#' /tmp/untar.err | sort | uniq -c | sort -rn | head -8
fallocate -l 4G "$m/swap.img"; chmod 600 "$m/swap.img"; mkswap -q "$m/swap.img" >/dev/null
( cd "$m/var/lib/pdmlite" && sha256sum --quiet -c "$p/vault.sha256" ) && echo "vault files identical: $(wc -l <"$p/vault.sha256")"
echo "netplan:"; tail -n +1 "$m"/etc/netplan/*.yaml
echo "netdev names in etc:"; grep -rIl -e enp0s31f6 -e nvme0 "$m/etc" "$m/opt" "$m/usr/local" 2>/dev/null || true
ls -ld "$m"/{proc,sys,dev,run,tmp,snap,boot/efi/EFI/ubuntu}; cat "$m/boot/efi/EFI/ubuntu/grub.cfg"
df -h "$m" "$m/boot" "$m/boot/efi"
