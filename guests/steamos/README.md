# SteamOS on the TV, virtual machine 101

It is meant to show games on the TV that run on the main PC (k, 2026-12-25). `pve` stands behind the TV, and its AMD Radeon RX 550 belongs to this
machine alone. **SteamOS isn't installed yet.** Nobody was found who has it running with this card in a virtual machine.

| | |
| --- | --- |
| Where | Virtual machine 101, `steamos`, on `pve` |
| Size | 6 threads, 8 GB memory, 64 GB thin disk |
| Graphics card | `0000:04:00`, picture and HDMI sound, in an IOMMU group of its own |
| Disk | Shown as an NVMe drive through `args`, because SteamOS is made for those. Proxmox doesn't list that disk under Hardware |
| Secure Boot | Off, without keys. Valve's guide turns it off too |
| Starts with the node | No, until it works |

## Make it again

The card is reserved when `pve` starts, so that it never has to be taken from a running driver. On `pve`:

```bash
cat > /etc/modprobe.d/steamos-gpu.conf <<END
options vfio-pci ids=1002:699f,1002:aae0 disable_vga=1
softdep amdgpu pre: vfio-pci
softdep snd_hda_intel pre: vfio-pci
END
printf 'vfio\nvfio_iommu_type1\nvfio_pci\n' > /etc/modules-load.d/steamos-gpu.conf
while read -r module; do   # each only once, also if this is run again
  grep -qx "$module" /etc/initramfs-tools/modules || echo "$module" >> /etc/initramfs-tools/modules
done < /etc/modules-load.d/steamos-gpu.conf
update-initramfs -u
systemctl reboot   # also stops vault and nas for some minutes
```

Then `lspci -nnk -s 04:00` says `vfio-pci` for both parts. The machine itself:

```bash
qm create 101 --name steamos --ostype l26 --machine q35 --bios ovmf --efidisk0 local-lvm:1,efitype=4m,pre-enrolled-keys=0 \
  --cpu host --cores 6 --memory 8192 --balloon 0 --scsihw virtio-scsi-single --net0 virtio,bridge=vmbr0 --vga std \
  --protection 1 --rng0 source=/dev/urandom --hostpci0 0000:04:00,pcie=1
pvesm alloc local-lvm 101 vm-101-disk-1 64G
qm set 101 --args "-drive file=/dev/pve/vm-101-disk-1,if=none,id=steamdisk,format=raw,cache=none,aio=native,discard=unmap -device nvme,drive=steamdisk,serial=steamos0,bootindex=5"
```

If a start says the disk isn't there, run `lvchange -ay pve/vm-101-disk-1`: Proxmox doesn't switch it on by itself.

## Tried on 2026-12-25

- After the restart, `vault`, `nas` and the 4 TB disk came back by themselves.
- Three starts and stops in a row with the card and an empty disk: no freeze, and `vault` kept running. Each start says
  `failed to reset PCI device`, but the log shows that the card's reset right after it succeeded.
- **Not tried:** a system in it that uses the card, a picture on the TV, a controller.
