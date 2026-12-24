# Photos and files, container 112

A shared drive for the home (k, 2026-12-25): photos and ordinary files. **CAD files stay in PDMLite** (k), where they have versions and
check-out. k chose a container with Samba and 500 GB. The other settings are Claude's proposal.

| | |
| --- | --- |
| Where | Container 112, `nas`, on `pve`. Debian 13, without rights on the node, 2 threads, 1 GB memory, 8 GB disk |
| Files | 500 GB on a volume of its own, `/srv/files` inside. It only takes what is used from `pve`, and gives it back after deleting |
| Address | `192.168.0.15`, set in the container. Network card `BC:24:11:5A:0E:15`, the same after a rebuild. **Not reserved on the modem yet** |
| In Windows | `\\nas\krist` and `\\nas\shared` |
| On Apple devices | `smb://nas.local`. Not tried |
| Folders | `krist` only for k, `shared` for everyone with a password |
| Who gets in | Only from home, only with a password. Nobody logs in to the container itself, and it has no SSH |
| Deleted files | Go to `Deleted files` in the same folder, for 30 days. **What is overwritten isn't kept** |
| Protocol | SMB 3 or newer. The files aren't encrypted on the disk |
| Way in | On `pve`: `pct enter 112` |
| Watched | `pve` reports when it stops or a disk is 85% full. The Pi checks port 445, once its part is installed |

There is no second copy of these files. RAID covers a failed drive, nothing else.

## Passwords

k types them, and keeps them in Dashlane. The same command changes one. From the main PC:

```bash
ssh -t root@192.168.0.10 pct exec 112 -- smbpasswd -a krist
```

**Another person:** add the name to `people=` in [create.sh](create.sh), copy it to `pve`, run it with `--apply`, and set their password in the same way.

## Make it larger

It can grow while it runs, and not shrink. First see what is free on `pve` with `pvesm status`: its storage is shared with `vault`.

```bash
pct set 112 --protection 0 && pct resize 112 mp0 +100G; pct set 112 --protection 1
```

## Build it again

On `pve`, with this folder copied there:

```bash
bash create.sh             # checks, changes nothing
bash create.sh --apply     # about 3 minutes
```

Then the passwords. **Deleting the container also deletes the files,** which is why Proxmox refuses it (`protection: 1`). To keep them, make the
new container first and move the volume to it with `pct move-volume 112 mp0 --target-vmid NEW --target-volume mp0`. Not tried.

## What has been tried

On 2026-12-25, with a temporary user, from inside the container: reading and writing, a 300 MB file that came back the same, odd names, no entry to
another person's folder, none without or with a wrong password, none with SMB 2, the recycle bin and emptying it, a restart, and that 2 GB
given up by deleting went back to `pve`. The main PC finds it by name. **Not tried:** Explorer, a phone, and the speed over the network.
