# Scripts

**These are a record of one move, not tools to run again.** The machines they were written for no longer exist in that form.

As used on 2026-12-24, with this home's names and addresses in them. **Read one before you run it, and change those first.** They stop
when something isn't as expected, but `optiplex-to-node.sh --install` erases a drive.

## machine-to-vm

Turns a running machine into a VM without a screen or USB stick. Used for `vault`.

1. `pack-for-move.sh`, on the machine with `sudo`: stops the vault and Docker, and packs all files. `--undo` puts it back.
2. Make the empty VM on `pve`: UEFI, a disk at least as big as the old one, network unplugged. Copy the pack to `/root/move`.
3. `build-vm-disk.sh`, on `pve`: the same partitions and identifiers, then the files. Compares every vault file with the original.
4. `prep-vm.sh`: network settings for the VM. `vm-disk.sh` has the functions that it uses.
5. Start it unplugged and look at it, switch the old machine off, plug the VM in.

The pack holds every secret of the machine. Delete it once a backup works.

## headless-node

Installs Proxmox on a machine without a screen. It needs a USB stick, and someone to press the power button.

1. `make-iso.sh`, on `pve`: an installer with all answers in it. Nobody knows the root password it sets. The main PC's key logs in.
2. `rehearse.sh`: the same install in a VM, on a bridge without a way out.
3. `swap.sh`, on `pve`: stops `vault` while the OptiPlex's old system runs, because they shared an address. Only needed that once.
4. `optiplex-to-node.sh`, on the machine: `--prepare` writes the stick, `--install` erases the drive and installs.
5. It turns itself off when it is done. Take the stick out and start it.

**What the rehearsal taught:**

- The installer asks for an address even when one is set. The modem would have given it `vault`'s. Hence VLAN 999.
- With the stick left in, it can install again and again. Hence turning off at the end, not restarting.
