# k's servers

How the systems work together, and what it takes to rebuild them. Context only: no secrets, CAD files or vault data.

- **[REBUILD.md](REBUILD.md)**: from nothing to working again, in order.
- **[scripts/](scripts/README.md)**: the scripts that built the Proxmox side.

**Everything runs inside a Proxmox cluster** (k, 2026-12-24), apart from the Pi, which watches it from outside, and the main PC.

Last brought up to date 2026-12-27.

## State

| Part | State |
| --- | --- |
| `pve`, the first node | Running |
| `vault`, VM 100: PDMLite. The old Pi-hole was removed on 2026-12-24 | Running on `pve` since 2026-12-24 |
| `pve2`, the second node | Running since 2026-12-24, with container 110. On Tailscale and without SSH passwords since the evening of 2026-12-25. Tailscale's key expiry was still on for both nodes then: k turns it off |
| The cluster, `home` | Both nodes joined on 2026-12-24 at 20:06. The Pi gives the third vote since that night: [how, and what to do in an emergency](https://github.com/kkstr/VaultAssist/blob/main/qdevice/README.md) |
| `pihole`, container 110 | On `pve2` since 2026-12-24 at 20:11. The whole house uses it since 20:21. See [guests/pihole](guests/pihole/README.md) |
| `nas`, container 112 | On `pve` since 2026-12-25. Photos and files for the home. See [StorageServer](https://github.com/kkstr/StorageServer) |
| `n8n`, container 113 | On `pve` since 2026-12-26. k connected it to Tailscale and made the owner's account the same day. It reads the vault with a key of its own, and asks Claude Code on `vault`. Both worked the same day. `pve`'s health report covers whether it runs and how full its disk is. The Pi doesn't check n8n itself. See [Automation](https://github.com/kkstr/Automation) |
| `games`, container 114 | Made on `pve2` on 2026-12-27 and moved to `pve` the same day, for more room (k). Minecraft, which only runs while somebody plays. Not on Tailscale yet: k connects it. `pve`'s health report covers whether the container runs and how full its disk is. See [GameServers](https://github.com/kkstr/GameServers) |
| Modem | Hands out Pi-hole, `192.168.0.13`, as the only DNS server. Reserves the addresses of both nodes, `vault`, `pihole`, `nas` and the Pi. Not yet `games`, `192.168.0.17` |
| Backups | **None.** The only full copy of the vault, with its history, is on `pve`, and so are the only copies of n8n's data and the Minecraft world, apart from the zip that came from |
| Watching both nodes from the Pi | Since 2026-12-24 at 20:55. Each node also reports its own health every 5 minutes |

## Machines

| | `pve` | `pve2` | `raspi` | Main PC |
| --- | --- | --- | --- | --- |
| Role | Runs the virtual machines and containers | Second node | Watches everything, sends email alerts, backup way in | CAD, and building the software |
| Hardware | Dell PowerEdge T630, two Xeon E5-2640 v3 (32 threads), 64 GB memory since 2026-12-25, AMD Radeon RX 550 with 4 GB. k wants that card for a virtual machine with SteamOS, on the TV | Dell OptiPlex 5000 SFF, i5-12500T (12 threads), 16 GB memory. It was `vault` until 2026-12-24 | Raspberry Pi 4, 4 GB | Ryzen 7 7800X3D, RTX 5080 |
| Drives | Nine SAS drives on a PERC H730, seen as one of 1.1 TB. RAID 10 (k). Eight are 300 GB and one is 600 GB, which may be a spare. Since 2026-12-25 also a 4 TB SATA disk (2.5 inch, about 29,000 hours) beside the RAID, for moving large data | One 256 GB NVMe, 44% of its rated life used | Not recorded here | Not recorded here |
| System | Proxmox VE 9.3.1 | Proxmox VE 9.3.1 | Debian 13 | Windows, SOLIDWORKS |
| Home address | `192.168.0.10` | `192.168.0.11` | `192.168.0.221` | From the modem |
| Management chip | iDRAC, at `192.168.0.177` from the modem on 2026-12-24. It also records when the case is opened. `pve` reports that to the Pi, which sends an email of its own since 2026-12-25: see VaultServer's `monitor/README.md` | None | None | Not recorded here |
| Log in | `ssh root@pve`, `https://pve:8006` | `ssh root@pve2`, `https://pve2:8006` | `ssh krist@raspi` | At the machine |

The modem is the gateway, `192.168.0.1`. SSH takes keys only. Away from home, everything is reached over Tailscale. No ports are opened.

## Logging in

From the main PC. The names go over Tailscale, also away from home. The addresses work at home without it, with the main PC's SSH key.

| Machine | By name | At home |
| --- | --- | --- |
| `pve` | `ssh root@pve` | `ssh root@192.168.0.10` |
| `pve2` | `ssh root@pve2` | `ssh root@192.168.0.11` |
| `vault`, VM 100 | `ssh krist@vault` | `ssh krist@192.168.0.110` |
| `raspi` | `ssh krist@raspi` | `ssh krist@192.168.0.221` |
| `pihole`, container 110 | `ssh -t root@pve2 pct enter 110` | `ssh -t root@192.168.0.11 pct enter 110` |
| `nas`, container 112 | `ssh -t root@pve pct enter 112` | `ssh -t root@192.168.0.10 pct enter 112` |
| `n8n`, container 113 | `ssh -t root@pve pct enter 113` | `ssh -t root@192.168.0.10 pct enter 113` |
| `games`, container 114 | `ssh -t root@pve pct enter 114` | `ssh -t root@192.168.0.10 pct enter 114` |

- **The Proxmox machines have only `root`,** because `pct`, `qm` and the cluster need it. `vault` and `raspi` have `krist`, with `sudo`.
- **"tailnet policy does not permit you to SSH as user ..."** means that the machine has no such user, or that Tailscale's access rules refuse it.
- **Tailscale SSH is on for all four**, so by name the login goes through Tailscale and not through the key. It may ask for a check in the browser first.
- **Without SSH:** the Proxmox page, then the guest, then **Console**. It takes `root`'s password, which SSH doesn't.

## What runs in Proxmox

One program per guest (k, 2026-12-24). A simple one is described in [guests/](guests/) and has no repository.

| ID | Name | What | Address | Size |
| --- | --- | --- | --- | --- |
| VM 100 | `vault` | Ubuntu Server 26.04: PDMLite on port 7300 | On `pve`. `192.168.0.110`, Tailscale `100.109.203.88` | 8 threads, 14 GB, 245 GB thin disk |
| Container 110 | `pihole` | Debian 13 with Pi-hole | On `pve2`. `192.168.0.13` | 2 threads, 1 GB, 8 GB disk |
| Container 112 | `nas` | Debian 13 with Samba: photos and files | On `pve`. `192.168.0.15` | 2 threads, 1 GB, 8 GB disk, 500 GB thin volume for the files, and the 4 TB disk |
| Container 113 | `n8n` | Debian 13, unprivileged, with n8n 3.7.6 and its code runner in Docker: see [Automation](https://github.com/kkstr/Automation) | On `pve`. Home address from the modem, not reserved, and nothing answers there. The only way in is over Tailscale: `https://n8n`, with the rest of k's Tailscale name | 4 threads, 4 GB, 32 GB thin disk |
| Container 114 | `games` | Alpine 3.24, unprivileged, with Minecraft 26.2 behind lazymc: see [GameServers](https://github.com/kkstr/GameServers) | On `pve`. `192.168.0.17` | 16 threads, up to 16 GB, about 15 MB while it sleeps. 32 GB thin disk |
| VM 101 | `steamos` | For games from the main PC on the TV, with the RX 550. Not installed yet: see [guests/steamos](guests/steamos/README.md) | On `pve`. No fixed address yet | 6 threads, 8 GB, 64 GB thin disk. Off |

VM 100 was a real machine, the OptiPlex, until 17:56 on 2026-12-24. It was copied file by file, so it kept its name, keys, Tailscale
identity and vault. Its network card has a new hardware address, and its home address is set inside it.

## How it fits together

```mermaid
flowchart LR
    PC["Main PC: SOLIDWORKS, File Explorer"] -->|"port 7300 over Tailscale"| VAULT
    subgraph CLUSTER["Proxmox"]
        subgraph PVE["pve"]
            VAULT["VM 100 vault: PDMLite"]
            NAS["Container 112 nas: Samba"]
            N8N["Container 113 n8n"]
            GAMES["Container 114 games: Minecraft"]
        end
        subgraph PVE2["pve2"]
            HOLE["Container 110 pihole"]
        end
    end
    PC -->|"HTTPS over Tailscale"| N8N
    N8N -->|"port 7300 over Tailscale, to read"| VAULT
    HOUSE["Devices at home"] -->|"names"| HOLE
    HOUSE -->|"photos and files"| NAS
    HOUSE -->|"wakes it by joining"| GAMES
    PI["raspi: Gatus, dashboard"] -->|"is it up?"| VAULT
    PI -->|"email"| K["k"]
```

**If one stops**

- **`pve`:** the vault stops, and so do n8n, Minecraft and the photos and files on `nas`. Tried on 2026-12-25, when k had it off from about 12:33 to 14:20: the internet, names, Pi-hole
  and `pve2` carried on, and `vault` and `nas` came back by themselves. **But the Pi went off at the same moment,** so nothing watched, and `pve2` had no
  majority. It is plugged into the T630, because there is no other socket for it yet. k will change that later. Until then no email comes when `pve` goes off. Files that are checked out stay editable on the PC.
- **`pve2`:** **Pi-hole stops, and with it the names in the house.** At `http://192.168.0.1`: **Settings > DNS IPv4 > DHCP > Apply**. The vault keeps running.
- **After a power cut,** `vault` starts when `pve` and either `pve2` or the Pi are back. If neither can be turned on, on `pve`:
  `bash /root/qdevice/qdevice-nodes.sh --alone`. `pvecm expected 1` no longer helps.
  **Tried on 2026-12-27:** k cut the power of both nodes and the Pi at 13:06:48, while the modem stayed on. Everything that starts by itself came back without
  a fault. Counted from the cut: `pve2` and the Pi after 80 seconds, names after 2:12, `pve` after 2:44, PDMLite after 3:25, Minecraft and n8n after 3:55, and
  `nas` last, after 4:29. After a sudden cut, Proxmox waits about 40 seconds for each disk of a container, and `nas` has two. **No email came:** the Pi was off
  as well, and by the time it watched again nothing failed three times in a row.
- **`raspi`:** everything keeps working, with 2 of 3 votes, and nobody is told when something breaks.

## Not decided or not done

1. A backup of VM 100 on another machine, with a restore that has been tried.
2. Deleting the packs with secrets: `/root/move` on `pve`.

## Where the details are

| Repository | What |
| --- | --- |
| [PDMLite](https://github.com/kkstr/PDMLite) | The vault software |
| [VaultServer](https://github.com/kkstr/VaultServer) | What is installed in `vault`, and the scripts that do it |
| [VaultAssist](https://github.com/kkstr/VaultAssist) | The Pi: monitoring and alerts |
| [StorageServer](https://github.com/kkstr/StorageServer) | `nas`: the shared drive for photos and files |
| [Automation](https://github.com/kkstr/Automation) | `n8n`: how container 113 is made |
| [GameServers](https://github.com/kkstr/GameServers) | `games`: how container 114 is made, and its mods |
