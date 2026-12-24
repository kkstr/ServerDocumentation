# ServerDocumentation

Context for how k's systems work, and what it takes to rebuild them. k asked for it on 2026-12-24: only context and useful scripts.

- **All systems run within a Proxmox cluster.** Think of them that way in every plan. The Pi stays outside, because it watches.
- **One program per guest** (k, 2026-12-24): each has its own container or virtual machine and one job. Small ones, such as Pi-hole, need no
  repository of their own: their notes and scripts live here, in `guests/`.
- **Update this in the same sitting as any change** to a node, guest, address or service, and change the date in `README.md`.
- Write only what has happened. Mark what is planned, not tried or not confirmed.
- Keep the details of one service in its own repository, and link to them.
- Never put in: passwords, keys, tokens, the public address, Wi-Fi names, a list of devices at home, CAD files, vault data, or the name of any
  company.
- `sudo`, the modem, and changes to the Proxmox nodes are k's to run or approve.
