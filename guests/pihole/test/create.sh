#!/bin/bash
# Tests where guests/pihole/create.sh agrees to make a new container, up to the command that makes it. With stand-ins for Proxmox and
# the network, in a folder of its own. It needs no root:  bash guests/pihole/test/create.sh
# shellcheck disable=SC2016 # Text in single quotes is meant as it is.
set -Eeuo pipefail
trap 'echo "failed at line $LINENO: $BASH_COMMAND" >&2; cat "$S/out" >&2' ERR
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
S=$(mktemp -d)
trap 'rm -rf "${S:?}"' EXIT
export S
sed "s#/etc/pve/nodes#$S/nodes#g; s#/var/lib/vz#$S/vz#g" "$here/create.sh" >"$S/create.sh"
mkdir -p "$S"/{bin,nodes/pve/lxc,nodes/pve2/lxc,vz/template/cache}
touch "$S/vz/template/cache/debian-13-standard_13.6-1_amd64.tar.zst" "$S/answering"
stand_in() { printf '#!/bin/bash\n%s\n' "$2" >"$S/bin/$1"; chmod 755 "$S/bin/$1"; }
stand_in id 'echo 0'
stand_in hostname 'cat "$S/hostname"'
stand_in ping 'grep -qxF "${!#}" "$S/answering"'
# A machine that drops ping still shows its network card.
stand_in ip 'case "$2" in show) if [ "$4" = "$(cat "$S/silent" 2>/dev/null)" ]; then echo "$4 lladdr 02:00:00:00:00:01 REACHABLE"; fi ;; esac'
# Making it is where this test ends. Proxmox refuses a number that any node has.
stand_in pct 'case $1 in
    config) cat "$S/nodes/$(cat "$S/hostname")/lxc/$2.conf" 2>/dev/null ;;
    create) if ls "$S"/nodes/*/lxc/"$2.conf" >/dev/null 2>&1; then echo "CT $2 already exists" >&2; exit 1; fi; echo "MAKING IT"; exit 9 ;;
    *) exit 1 ;;
esac'
export PATH=$S/bin:$PATH

on() { echo "$1" >"$S/hostname"; }
answering() { printf '%s\n' "$@" >"$S/answering"; }
run() { rc=0; bash "$S/create.sh" "$@" >"$S/out" 2>&1 || rc=$?; }
makes() { run "$@"; [ "$rc" = 9 ] && grep -x 'MAKING IT' "$S/out" >/dev/null; }
refuses() { # TEXT ARGUMENTS
    run "${@:2}"; [ "$rc" = 1 ] && grep -F -- "$1" "$S/out" >/dev/null && ! grep 'MAKING IT' "$S/out" >/dev/null
}
left=$S/nodes/pve2/lxc/110.conf

echo "== On pve2, as always"
on pve2; answering 192.168.0.11; makes --apply
answering 192.168.0.11 192.168.0.13; refuses 'already uses 192.168.0.13' --apply

echo "== On pve only when asked for, and with pve2 off"
on pve; answering; refuses 'REBUILD.md' --apply
makes --apply --here
answering 192.168.0.11; refuses 'pve2 answers' --apply --here
answering; echo 192.168.0.11 >"$S/silent"; refuses 'pve2 answers' --apply --here
echo 192.168.0.13 >"$S/silent"; refuses 'already uses 192.168.0.13' --apply --here; rm "$S/silent"
run --here; [ "$rc" = 2 ]

echo "== What the lost node left behind: said, and never touched"
echo 'hostname: pihole' >"$left"
refuses 'number 110 is on pve2' --apply
refuses "mv $left" --apply --here
answering 192.168.0.11; refuses 'pve2 answers' --apply --here
answering 192.168.0.13; refuses 'already uses 192.168.0.13' --apply --here
[ "$(cat "$left")" = 'hostname: pihole' ]
answering; mv "$left" "$S/aside"; makes --apply --here

echo; echo "all passed"
