#!/bin/bash
# Turns the OptiPlex into the Proxmox node pve2 without a screen. Run it on the OptiPlex's OLD system, never on the vault VM.
#   sudo bash optiplex-to-node.sh --prepare   wipe the USB stick and put the installer on it, then switch the old vault, Pi-hole
#                                             and Tailscale off here and move this machine to 192.168.0.11. Your session ends:
#                                             log in again with  ssh krist@192.168.0.11
#   sudo bash optiplex-to-node.sh --install   ERASES THIS MACHINE'S DRIVE: starts the installer from the stick, once
# Until --install, nothing on the drive is deleted.
set -euo pipefail
export LC_ALL=C
iso=/home/krist/pve2-auto-vlan.iso
sum=4f8d00f847900194d466238e32570caa8acc479af1c4d2c2733230b3a6e2e858
new=192.168.0.11
die() { echo "STOPPED: $*" >&2; exit 1; }

# The one USB drive. Anything unclear stops it.
find_stick() {
    local list
    list=$(lsblk -dnpo NAME,TRAN,TYPE | awk '$2=="usb" && $3=="disk" {print $1}')
    [ "$(wc -w <<<"$list")" -eq 1 ] || die "expected exactly one USB drive, found: ${list:-none}"
    stick=$list
    [ "$(blockdev --getsize64 "$stick")" -ge "$(stat -c %s "$iso")" ] || die "$stick is too small"
}
# Reads back as many bytes as the installer has, past the memory's copy.
stick_is_right() {
    blockdev --flushbufs "$stick"
    [ "$(head -c "$(stat -c %s "$iso")" "$stick" | sha256sum | cut -d' ' -f1)" = "$sum" ]
}
# An entry that is used for the next start only. Without the stick, or if it fails, the usual order applies.
boot_stick_once() {
    local part old n
    part=$(lsblk -nrpo NAME,PARTTYPE "$stick" | awk 'tolower($2) ~ /^(c12a7328-f81f-11d2-ba4b-00a0c93ec93b|0xef)$/ {print $1; exit}')
    [ -n "$part" ] || die "no startup partition on the stick"
    for old in $(efibootmgr | sed -n 's/^Boot\([0-9A-F]\{4\}\)\*\{0,1\} pve2-installer.*/\1/p'); do efibootmgr -q -b "$old" -B; done
    efibootmgr -q -C -d "$stick" -p "$(cat "/sys/class/block/${part##*/}/partition")" -L pve2-installer -l '\EFI\BOOT\BOOTX64.EFI'
    n=$(efibootmgr | sed -n 's/^Boot\([0-9A-F]\{4\}\)\*\{0,1\} pve2-installer.*/\1/p' | head -1)
    [ -n "$n" ] || die "could not add the stick to the startup list"
    efibootmgr -q -n "$n"
    efibootmgr | grep -q "^BootNext: $n" || die "could not choose the stick for the next start"
}

[ "${BASH_SOURCE[0]}" = "$0" ] || return 0
[ "$(id -u)" = 0 ] || die "run it with sudo"
[ "$(systemd-detect-virt || true)" = none ] || die "this is a virtual machine, not the OptiPlex. Nothing was done"
[ "$(cat /sys/class/net/enp0s31f6/address)" = 6c:3c:8c:37:a6:f1 ] || die "this is not the OptiPlex. Nothing was done"
[ -r "$iso" ] || die "$iso is missing"

case "${1-}" in
--prepare)
    echo "Checking the installer"; [ "$(sha256sum < "$iso" | cut -d' ' -f1)" = "$sum" ] || die "the installer is damaged"
    find_stick
    echo; lsblk -o NAME,SIZE,MODEL,LABEL "$stick"; echo
    read -rp "Everything on this USB stick will be lost. Type WIPE to go on: " a; [ "$a" = WIPE ] || die "nothing was done"
    for p in $(lsblk -nrpo NAME "$stick"); do umount "$p" 2>/dev/null || true; done
    echo "Writing the stick. This takes a few minutes"
    dd if="$iso" of="$stick" bs=4M oflag=direct conv=fsync status=progress
    stick_is_right || die "the stick does not read back right. Try another one. Nothing else was changed"
    partprobe "$stick" 2>/dev/null || true
    cat > /etc/netplan/99-node.yaml <<EON
network:
  version: 2
  ethernets:
    enp0s31f6:
      dhcp4: false
      addresses: [$new/24]
      routes: [{to: default, via: 192.168.0.1}]
EON
    chmod 600 /etc/netplan/99-node.yaml
    netplan generate || { rm /etc/netplan/99-node.yaml; die "the new network settings are not valid. Nothing was switched off"; }
    echo
    echo "The stick is ready. Switching to $new now, and this session will stop answering."
    echo "Close it and log in again with:  ssh krist@$new"
    # On its own, so that it finishes when this session is cut off.
    systemd-run --quiet --collect --unit=to-node bash -c "
        systemctl disable --now pdmlite docker.socket docker containerd vaultserver-health.timer pdmlite-verify.timer
        systemctl disable --now tailscaled
        netplan apply; sleep 2
        ip addr show dev enp0s31f6 | grep -q 192.168.0.110/ && ip addr del 192.168.0.110/24 dev enp0s31f6
        true"
    ;;
--install)
    ip -4 addr show dev enp0s31f6 | grep -q "$new/" || die "run --prepare first"
    ! ip -4 addr show dev enp0s31f6 | grep -q "192.168.0.110/" || die "this machine still has the vault's address"
    find_stick
    echo "Checking the stick"; stick_is_right || die "the stick is not right. Run --prepare again"
    echo; echo "THIS ERASES THE OPTIPLEX'S DRIVE, WITH THE OLD COPY OF THE VAULT ON IT. It can't be undone."
    read -rp "Type ERASE to go on: " a; [ "$a" = ERASE ] || die "nothing was erased"
    boot_stick_once
    echo "Restarting into the installer. The OptiPlex turns itself off when it is done (about 5 to 10 minutes). Then pull the stick out and press its power button."
    sync; systemctl reboot
    ;;
*) sed -n '2,8p' "$0"; exit 2 ;;
esac
