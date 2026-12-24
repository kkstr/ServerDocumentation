# Rebuild from nothing

**Not tried as a whole.** Each step says what has been done for real. Passwords and keys are in Dashlane, never here.

**You need:** a USB stick, the main PC with these repositories, and Dashlane. A screen is needed for `pve` only.

**What can't be rebuilt:** the vault's files and their history. There is no backup yet, so if `pve`'s drives are lost, so are they. The main PC
only has the current version of the files that were opened there.

## 1. `pve`, the first node

Done by k. How the RAID was set up isn't recorded.

1. Install Proxmox VE from its ISO: name `pve`, address `192.168.0.10/24`, gateway `192.168.0.1`, DNS `9.9.9.9` (not Pi-hole, which runs
   in this cluster). Default storage: `local` and `local-lvm`.
2. In **Updates > Repositories**, disable the enterprise entries and add **No-Subscription**.
3. Add the main PC's public key to `/root/.ssh/authorized_keys`, and check that it logs in.
4. Tailscale (done 2026-12-24), then turn key expiry off for `pve` in its admin page:

   ```bash
   curl -fsSL https://tailscale.com/install.sh | sh
   tailscale up --accept-dns=false
   ```

5. Turn SSH passwords off:

   ```bash
   echo 'PasswordAuthentication no' > /etc/ssh/sshd_config.d/10-keys-only.conf
   sshd -t && systemctl reload ssh
   ```

## 2. `vault`, VM 100

- **From a backup, once there is one:** restore it in Proxmox. Nothing else is needed.
- **Without one:** make a VM (Ubuntu Server 26.04, UEFI, 8 threads, 14 GB, `192.168.0.110`) and follow
  [VaultServer's RESTORE.md](https://github.com/kkstr/VaultServer/blob/main/RESTORE.md). The vault starts empty.
- **From a real machine that still runs:** [scripts/machine-to-vm](scripts/README.md#machine-to-vm). Done 2026-12-24.

Set it to start at boot. **Never run two copies of `vault`:** they share addresses and a Tailscale identity.

## 3. `pve2`, the second node

- **With a screen:** as `pve`, with the name `pve2` and `192.168.0.11/24`.
- **Without one:** [scripts/headless-node](scripts/README.md#headless-node). Done on 2026-12-24, after a rehearsal in a VM. Then:
  the same update source as `pve`, all updates, a restart, and `passwd` over SSH, because nobody knows the installer's password.

## 4. The cluster (done 2026-12-24)

`pve2` must have no guests, and run the same version.

1. On `pve`: `pvecm create home --link0 192.168.0.10`
2. On `pve2`: `pvecm add 192.168.0.10`, with `pve`'s root password.
3. `pvecm status` on either should list both.
4. The third vote, if k chooses one.

**If joining says "hostname verification failed",** the first node's certificate has an old address. On `pve`:
`pvecm updatecerts --force && systemctl restart pveproxy pvedaemon`. **If it says 401,** the password isn't `pve`'s.

## 5. Pi-hole, container 110 (done 2026-12-24)

Follow [its notes](guests/pihole/README.md#build-it-again), then
[point the modem at it](guests/pihole/README.md#the-whole-house-through-the-modem).

## 5b. The modem's reserved addresses (done 2026-12-24)

At `http://192.168.0.1`, **Settings > LAN > Reserved IPv4 Address**. After a modem reset, all of them are gone.

| Address | Network card | Machine |
| --- | --- | --- |
| `192.168.0.10` | `14:18:77:65:88:da` | `pve` |
| `192.168.0.11` | `6c:3c:8c:37:a6:f1` | `pve2`. The modem still names it `vault` |
| `192.168.0.13` | `bc:24:11:e1:ad:25` | `pihole` |
| `192.168.0.110` | `bc:24:11:33:29:ab` | `vault` |
| `192.168.0.221` and `.222` | the Pi's own two | `raspi`, by cable and Wi-Fi |

The first four set their address themselves. The reservation keeps the modem from giving it to something else.

## 6. The Pi

[VaultAssist's RESTORE.md](https://github.com/kkstr/VaultAssist/blob/main/RESTORE.md). It doesn't depend on Proxmox.

## 7. The main PC

Install the add-in from the same PDMLite commit as the server, `2dfe0df` today. The server's address is `http://100.109.203.88:7300`.

## Check

- `http://raspi` shows everything green.
- The vault folder on the main PC lists its files, and one opens.
- `sudo pdmlite verify` on `vault` finds no damage.
