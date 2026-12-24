#!/bin/bash
# On pve: tries the installer in VM 900, on a bridge without a way out. Undo: qm destroy 900; ip netns del seal; ip link del vmbr99
set -euo pipefail
ip link add vmbr99 type bridge; ip link set vmbr99 up
ip netns add seal; ip link add sealA type veth peer name sealB; ip link set sealA master vmbr99 up; ip link set sealB netns seal
ip netns exec seal ip addr add 192.168.0.1/24 dev sealB; ip netns exec seal ip link set sealB up
qm create 900 --name pve2-rehearsal --machine q35 --bios ovmf --efidisk0 local-lvm:1,efitype=4m,pre-enrolled-keys=1 --cpu host --cores 6 --memory 8192 --balloon 0 --net0 e1000e=6C:3C:8C:37:A6:F1,bridge=vmbr99 --vga std >/dev/null
pvesm alloc local-lvm 900 vm-900-disk-1 $((500118192/2)) >/dev/null
cp --sparse=always /root/pve2/pve2-auto-vlan.iso /root/pve2/stick.img
qm set 900 --args "-drive file=/dev/pve/vm-900-disk-1,if=none,id=nv,format=raw,discard=unmap -device nvme,serial=REHEARSAL,drive=nv,bootindex=2 -device qemu-xhci,id=ux -drive file=/root/pve2/stick.img,if=none,id=st,format=raw -device usb-storage,bus=ux.0,drive=st,bootindex=1,removable=on" >/dev/null
qm start 900; qm status 900
