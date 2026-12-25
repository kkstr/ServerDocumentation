# Pi-hole, container 110

Pi-hole answers name lookups and refuses the ones for ads and trackers. It has a small Linux container of its own on Proxmox, and no
repository of its own, because it is simple (k, 2026-12-24). This folder is all there is about it. The settings are Claude's proposal.

**State on 2026-12-24, evening:** the whole house uses it since 20:21, when the modem was set to hand it out as the only DNS server. So a restart
of the container or of `pve2` stops names in the house. The old one on `vault` was removed the same evening.

| | |
| --- | --- |
| Where | Container 110, `pihole`, on `pve2`. Debian 13, without rights on the node, 2 threads, 1 GB memory, 8 GB disk |
| Address | `192.168.0.13`, set in the container. Network card `BC:24:11:E1:AD:25`, the same after a rebuild |
| Admin page | `http://192.168.0.13:8080/admin/`, or encrypted at `https://192.168.0.13/admin/`, where the browser warns about Pi-hole's own certificate |
| Password | The same one as the old Pi-hole's, in Dashlane |
| Reserved | On the modem since 2026-12-24, for that network card. The modem hands out all of `192.168.0.2` to `.254`, so without it another device could get the same address |
| Version | Core v6.7, web v6.6.2, FTL v6.9.1, from Pi-hole's own installer. No Docker |
| Asks | Quad9, `9.9.9.9` and `149.112.112.112`. For its own lookups too, never itself |
| Answers | Only addresses on the home network |
| Lists | StevenBlack's and hagezi's "multi", renewed every Sunday morning |
| History | Who looked up what, for 30 days |
| Way in | On `pve2`: `pct enter 110`. It has no SSH |
| Starts | With `pve2`. After both nodes were off, once `pve2` and either `pve` or the Pi are on, because the Pi has a vote since 2026-12-24 |

## Still to do

1. Pointing the Pi at it: done 2026-12-24. After a rebuild, with VaultAssist's files copied to the Pi, k runs there:

   ```bash
   sudo bash ~/VaultAssist/setup/gatus.sh --apply && sudo bash ~/VaultAssist/setup/dashboard.sh --apply
   ```

   `http://raspi` should then show Pi-hole green, with its numbers. If it says that Pi-hole refuses the password, make a new app password (**Settings >
   Web interface / API > Expert > Configure app password**) and run `sudo bash ~/VaultAssist/setup/dashboard.sh --apply --new-keys`.
2. **The main PC's Wi-Fi** still has `192.168.0.110` set by hand. It can't look up names until it is back on automatic DNS.

The dashboard signs in over `https` and trusts only this container's certificate, so its password isn't readable on the home network. A
browser on port 8080 does send the password unencrypted.

## Removing the old one (done 2026-12-24)

[remove-from-vault.sh](remove-from-vault.sh) removes Pi-hole from `vault`: its container, settings, history of lookups, image, network, password file,
kernel setting (`ip_nonlocal_bind`) and files in `~/VaultServer`. Docker stays, because PDMLite's upgrades are built in it. It refuses unless the new
Pi-hole answers and blocks and the vault answers. **There is no way back** except a snapshot or backup of `vault`.

Settings were copied on 2026-12-24 at 17:45. The script says so if the number of lists or names has changed since then, and how
many devices still asked the old one in the last 10 minutes.

With this folder copied to `vault`, k logs in to it and runs the check, then the removal:

```bash
sudo bash ~/pihole/remove-from-vault.sh
sudo bash ~/pihole/remove-from-vault.sh --apply
```

It asks to type `remove pihole`. Afterwards ports 53 and 8080 are closed on `vault`, and `/health` still answers.

## The whole house, through the modem

The modem is a Telstra Smart Modem 4 (Sagemcom, profile `telstra_f5988`). It has handed out this Pi-hole since 2026-12-24 at 20:21.

**Its page can't do this by itself.** **Settings > DNS IPv4** only offers a list of public providers, and its two address boxes are read-only. It
worked by choosing STATIC and another provider than the one shown, because **Apply** only works after a real change, and then changing the field
`servers` in the page's own request to `/api/v1/dns/ipv4` to `192.168.0.13`. The request is form-encoded, not JSON. The modem answered 204. Its page
labels it Cloudflare. **A modem update or reset may undo it**, and the label doesn't show whether it has.

Devices switch when they renew their lease, up to a day, or when they reconnect. `ipconfig /all` on Windows should then name `192.168.0.13`, and
`ad.doubleclick.net` should give `0.0.0.0`.

**To undo, also when Pi-hole is down and names don't work:** at `http://192.168.0.1`, which works without DNS, **Settings > DNS IPv4 > DHCP > Apply**.

**IPv6 on the home network is off on the modem** (k, 2026-12-24), under **Settings > LAN > LAN / DHCP IPv6 > LAN IPv6 Address Settings**. With it on, the modem
also hands out itself as an IPv6 DNS server, and those lookups skip Pi-hole. A reset turns it on again.

`vault`, `pve2` and the Pi ask Quad9 themselves, so they don't depend on Pi-hole, and the Pi can still send its emails.

**What Pi-hole can't do:** block YouTube's ads, or anything on a device with its own encrypted DNS, a VPN or iCloud Private Relay.

## Away from home

The container isn't on Tailscale, so there is no blocking away from home, and the admin page needs a way through `vault`:
`ssh -L 8080:192.168.0.13:8080 krist@vault`, then `http://localhost:8080/admin/`. The old one could be reached over Tailscale.

## Updating

Debian's security updates install by themselves. Pi-hole's don't. On `pve2`, after an export (**Settings > Teleporter > Export**):

```bash
pct exec 110 -- /usr/local/bin/pihole -up
```

Names stop for a moment. The export holds the password's hash and local names, so never put it in Git.

## Build it again

On `pve2`, with this folder copied there:

```bash
bash create.sh             # checks, changes nothing
bash create.sh --apply     # about 3 minutes
pct exec 110 -- /usr/local/bin/pihole setpassword
```

**If `pve2` is lost for good,** it can be made on `pve` with `--apply --here`. First do what
[REBUILD.md](../../REBUILD.md#if-only-one-node-is-lost) says, so that there are never two.

It has the two lists and the settings above. **Settings > Teleporter > Import** brings the rest back. The certificate is new, so print it,
put it in VaultAssist as `dashboard/pihole.crt`, copy that to the Pi and run `dashboard.sh --apply` there, with `--new-keys` if the app password is new:

```bash
pct exec 110 -- openssl x509 -in /etc/pihole/tls.pem
```

[create.sh](create.sh) downloads Debian's template through Proxmox, Debian's packages, Pi-hole's installer (its checksum is fixed) and what that fetches from
Pi-hole's GitHub and `ftl.pi-hole.net`, and the two block lists.

## What has been tried

[test/create.sh](test/create.sh) tries on GitHub, with stand-ins, where `create.sh` agrees to make a new one. On 2026-12-24:

- `create.sh` from nothing, with and without old settings, and again on a finished one. It has not been run from nothing on `pve2`: the
  container was made on `pve` and moved.
- The same 2 lists, 288,982 names and password as the old one's copy. 51 public names gave the same blocked or allowed answer as the old one, 24 of
  them blocked. An ad name gives `0.0.0.0` over UDP and TCP.
- An asker from outside the home network gets no answer.
- On `pve2` it answered 5 seconds after a restart of the container. A restart of the node has not been tried.
- `remove-from-vault.sh`, run by k on `vault`. Afterwards its processes, ports 53 and 8080, files and kernel setting were gone, and the vault was healthy.
