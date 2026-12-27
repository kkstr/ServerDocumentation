# Rebuild from nothing

**Not tried as a whole.** Each step says what has been done for real. Passwords and keys are in Dashlane, never here.

**You need:** a USB stick, the main PC with these repositories, and Dashlane. A screen is needed for `pve` only.

**What can't be rebuilt:** the vault's files and their history, n8n's data (workflows, logins, history), and the Minecraft world. There is no backup yet, so if `pve`'s
drives are lost, so are they. The main PC only has the current version of the files that were opened there.

**First, names.** The modem hands out Pi-hole, which runs in this cluster. If it is down, nothing at home can look up a name, so nothing can be
downloaded. At `http://192.168.0.1`: **Settings > DNS IPv4 > DHCP > Apply**. Step 5 undoes that. The names `pve`, `vault` and `raspi` only work with
Tailscale, so use the addresses below until it runs.

## If only one node is lost

The other keeps its guests running, and can still start and change them, as long as the Pi gives its vote. Only when the lost node is **really off
and won't come back as it was**, on the one that is left (tried on throwaway systems, not here), with the Pi on:

```bash
pvecm delnode pve2      # the lost one's name
pvecm qdevice remove    # the Pi's vote. Set it up again with the new node
```

**Make sure that it stays off** before anything of it is made again: pull its power cable and its network cable, and put a note on it. Not
answering isn't enough, because a machine that hangs or has a loose cable can come back. Two copies of Pi-hole or `vault` with one address would break
both. Never turn it on at home again as it was. A node that joins later starts from a new installation.

- **`pve2` lost:** Pi-hole is gone. Do names, above, and the two commands. Then, on `pve`, with the folder `guests/pihole` copied there:

  ```bash
  mv /etc/pve/nodes/pve2/lxc/110.conf /root/pve2-110.conf   # its settings, put aside: Proxmox refuses a second 110
  bash create.sh --apply --here
  ```

  It refuses while `pve2` or Pi-hole's address answers, and never deletes anything of `pve2` (only tried with stand-ins). Then the password, certificate
  and lists, as in [its notes](guests/pihole/README.md#build-it-again), the modem again, and steps 3, 4 and 4a for a new node.
- **`pve` lost:** the vault, n8n's data and the Minecraft world are gone without a backup. **Don't erase its drives:** they may still be readable.

## 1. `pve`, the first node

Done by k. The drives are in RAID 10 on the PERC H730, one virtual drive of 1.1 TB. Make that in the controller first. The exact settings aren't recorded.

1. Install Proxmox VE from its ISO: name `pve`, address `192.168.0.10/24`, gateway `192.168.0.1`, DNS `9.9.9.9` (not Pi-hole, which runs
   in this cluster). Default storage: `local` and `local-lvm`.
2. In **Updates > Repositories**, disable the enterprise entries and add **No-Subscription**.
3. Add the main PC's public key to `/root/.ssh/authorized_keys`, and check that it logs in.
4. Tailscale (done 2026-12-24), then turn key expiry off for `pve` in its admin page:

   ```bash
   curl -fsSL https://tailscale.com/install.sh | sh
   tailscale up --accept-dns=false   # prints a sign-in link. Don't save or share it
   tailscale set --ssh --auto-update
   ```

5. Turn SSH passwords off:

   ```bash
   echo 'PasswordAuthentication no' > /etc/ssh/sshd_config.d/10-keys-only.conf
   sshd -t && systemctl reload ssh
   ```

## 2. `vault`, VM 100

- **From a backup, once there is one:** restore it in Proxmox. Nothing else is needed.
- **Without one:** make a VM with the settings below and follow
  [VaultServer's RESTORE.md](https://github.com/kkstr/VaultServer/blob/main/RESTORE.md). The vault starts empty.
- **From a real machine that still runs:** [scripts/machine-to-vm](scripts/README.md#machine-to-vm). Done 2026-12-24.

| Setting | Value |
| --- | --- |
| System | Ubuntu Server 26.04, machine `q35`, UEFI (`ovmf`) with an EFI disk and Secure Boot's keys |
| Processor and memory | 8 cores of type `x86-64-v3`, 14336 MB, no ballooning |
| Disk | 245 GB on `local-lvm`, `virtio-scsi-single`, with discard, SSD and IO thread on |
| Network | `virtio` on `vmbr0`, card `BC:24:11:33:29:AB`, so that the modem's reservation fits. Its address is `192.168.0.110` |

Set it to start at boot. **Never run two copies of `vault`:** they share addresses and a Tailscale identity.

## 3. `pve2`, the second node

- **With a screen:** as `pve`, with the name `pve2` and `192.168.0.11/24`.
- **Without one:** [scripts/headless-node](scripts/README.md#headless-node). Done on 2026-12-24, after a rehearsal in a VM. Then:
  the same update source as `pve`, all updates, a restart, and `passwd` over SSH, because nobody knows the installer's password.
- **So that it turns on again after a power cut:** in its BIOS, **AC Recovery** on **Last Power State**. It was off until 2026-12-27. `pve` has the same in its iDRAC.
- **Either way**, then steps 3 to 5 of `pve`: the key, Tailscale and SSH passwords off. Done for `pve2` on 2026-12-25. If the old `pve2` is
  still in Tailscale's list of machines, remove it there first, so that the name is free.

## 4. The cluster (done 2026-12-24)

`pve2` must have no guests, and run the same version.

1. On `pve`: `pvecm create home --link0 192.168.0.10`
2. On `pve2`: `pvecm add 192.168.0.10`, with `pve`'s root password.
3. `pvecm status` on either should list both.
4. The third vote, on the Pi: the steps in [VaultAssist](https://github.com/kkstr/VaultAssist/blob/main/qdevice/README.md).

**If joining says "hostname verification failed",** the first node's certificate has an old address. On `pve`:
`pvecm updatecerts --force && systemctl restart pveproxy pvedaemon`. **If it says 401,** the password isn't `pve`'s.

## 4a. The nodes' health reports to the Pi (done 2026-12-24)

Once the Pi runs (step 6), on **both** nodes: without them nobody hears of a dead drive or a stopped guest. Copy `setup` and `monitor` from VaultServer to
`/root/VaultServer`, and follow [its notes](https://github.com/kkstr/VaultServer/blob/main/monitor/README.md#the-proxmox-servers-on-both-since-2026-12-24):

```bash
bash /root/VaultServer/setup/monitor.sh --apply
```

Do it last, because it counts the drives that are there. After adding the 4 TB disk or another drive, run it again.

## 5. Pi-hole, container 110 (done 2026-12-24)

Follow [its notes](guests/pihole/README.md#build-it-again), then
[point the modem at it](guests/pihole/README.md#the-whole-house-through-the-modem).

## 5a. Photos and files, container 112 (done 2026-12-25)

Follow [its notes](https://github.com/kkstr/StorageServer#build-it-again). The files themselves have no copy to bring back.

## 5b. The modem's reserved addresses (done 2026-12-24)

At `http://192.168.0.1`, **Settings > LAN > Reserved IPv4 Address**. After a modem reset, all of them are gone.

| Address | Network card | Machine |
| --- | --- | --- |
| `192.168.0.10` | `14:18:77:65:88:da` | `pve` |
| `192.168.0.11` | `6c:3c:8c:37:a6:f1` | `pve2`. The modem still names it `vault` |
| `192.168.0.13` | `bc:24:11:e1:ad:25` | `pihole` |
| `192.168.0.15` | `bc:24:11:5a:0e:15` | `nas`, since 2026-12-25 |
| `192.168.0.110` | `bc:24:11:33:29:ab` | `vault` |
| `192.168.0.221` and `.222` | the Pi's own two | `raspi`, by cable and Wi-Fi |

All but the Pi set their address themselves. The reservation keeps the modem from giving it to something else.

## 5c. SteamOS on the TV, virtual machine 101 (not finished)

Follow [its notes](guests/steamos/README.md#make-it-again). Nothing depends on it, so it can wait. It restarts `pve` once.

## 5d. n8n, container 113 (made 2026-12-26)

Follow [its notes](https://github.com/kkstr/Automation#build-it-again-or-change-it), then [connect it](https://github.com/kkstr/Automation#connect-it-once).
Then make its key for the vault, and the one for Claude, as written there. Its data has no copy to bring back. It needs no reserved address, and nothing depends on it, so it can wait.

## 5e. Game servers, container 114 on `pve` (made 2026-12-27)

Follow [its notes](https://github.com/kkstr/GameServers#build-it-again-or-change-it), then [connect it](https://github.com/kkstr/GameServers#connect-it-once).
The world needs a zip: without a backup, only the one it started from is left. Reserve `192.168.0.17` in the modem. Nothing depends on it, so it can wait.

## 6. The Pi

[VaultAssist's RESTORE.md](https://github.com/kkstr/VaultAssist/blob/main/RESTORE.md). It doesn't depend on Proxmox.

## 7. The main PC

Install the add-in from PDMLite commit `77f956f`, with the server at `3129f02` (2026-12-25). Nothing in the server changed between the two. Otherwise use the same commit for both. The server's address is `http://100.109.203.88:7300`.

## Check

- `http://raspi` shows everything green.
- The vault folder on the main PC lists its files, and one opens.
- `sudo pdmlite verify` on `vault` finds no damage.
