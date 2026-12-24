#!/bin/bash
# Removes the old Pi-hole from vault, now that Pi-hole has a container of its own. Run it on vault, logged in to it:
#
#   sudo bash remove-from-vault.sh            check only, changes nothing (the default)
#   sudo bash remove-from-vault.sh --apply    remove it. It asks you to type a confirmation first
#
# DELETED FOR GOOD: the old Pi-hole's container, settings and history of lookups, its image and network, its password file, its
# kernel setting, and its files in ~/VaultServer. There is no way back except a snapshot or backup of vault.
# Left alone: Docker itself, which PDMLite's upgrades need, everything else in it, PDMLite, Tailscale and the network settings.
# It is safe to run twice. Exit status: 0 it is gone, 3 there is something to remove (check only), 1 refused or failed.
set -euo pipefail
export LC_ALL=C
export PATH="$PATH:/usr/local/sbin:/usr/sbin:/sbin"

new=192.168.0.13 # Pi-hole's own container.
health=http://100.109.203.88:7300/health
volume=pihole_etc
network=pihole_default
files=(/etc/vaultserver/pihole-password # Only this one: report.conf beside it is for the reports to the Pi.
    /etc/sysctl.d/60-pihole.conf
    /home/krist/VaultServer/services/pihole
    /home/krist/VaultServer/setup/pihole.sh
    /home/krist/VaultServer/setup/test-pihole.sh
    /home/krist/VaultServer/setup/test-pihole.exp)
answer="remove pihole"

fail() { echo "refused: $*" >&2; exit 1; }
problems=0
result() { if [ "$1" = yes ]; then echo "ok:      $2"; else echo "MISSING: $2"; problems=$((problems + 1)); fi; }
yes_if() { if "$@" >/dev/null 2>&1; then echo yes; else echo no; fi; }
ask() { dig +short +time=3 +tries=2 "@$new" "$1" A; }
new_works() { ask example.com | grep -E '^[1-9][0-9]*(\.[0-9]+){3}$' >/dev/null && [ "$(ask ad.doubleclick.net)" = 0.0.0.0 ]; }
vault_answers() { [ "$(curl -fsS --max-time 5 "$health")" = ok ]; }
has_container() { docker container inspect pihole >/dev/null 2>&1; }
ours() { [ "$(docker container inspect -f '{{index .Config.Labels "com.docker.compose.project"}}' pihole)" = pihole ]; }
has_volume() { docker volume inspect "$volume" >/dev/null 2>&1; }
has_network() { docker network inspect "$network" >/dev/null 2>&1; }
images() { { docker image ls -q --filter reference=pihole/pihole; docker image ls -q --filter reference=vaultserver/pihole; } | sort -u; }
closed() { [ -z "$(ss -Hlntu "sport = :$1" | awk '{print $5}' | grep -v '^127\.' || true)" ]; }
own_lookups() { getent ahostsv4 example.com; }
# What must be the same afterwards.
others() { docker ps -a --format '{{.Names}} {{.Image}} {{.State}}' | grep -v '^pihole ' | sort || true; }
state() { others; docker volume ls -q | grep -vx "$volume" || true; systemctl is-active docker tailscaled pdmlite || true; ip -4 -o address show | awk '$2 !~ /^(br-|veth|docker)/ {print $2, $4}'; }

case "$#:$*" in
    0:) apply=no ;;
    1:--apply) apply=yes ;;
    *) echo "usage: sudo bash remove-from-vault.sh [--apply]" >&2; exit 2 ;;
esac
[ "$(id -u)" -eq 0 ] || fail "this needs sudo"
[ "$(hostname)" = vault ] || fail "this is not the machine called vault"
for command in docker dig curl ss; do command -v "$command" >/dev/null || fail "the command $command is not here"; done
docker info >/dev/null 2>&1 || fail "Docker does not answer"

found=()
if has_container; then
    ours || fail "the container called pihole was not made by VaultServer's compose.yaml"
    found+=("the container pihole")
fi
if has_volume; then found+=("the volume $volume: its settings and the history of lookups"); fi
if has_network; then found+=("the network $network"); fi
if [ -n "$(images)" ]; then found+=("its image, $(images | wc -l) in all"); fi
for file in "${files[@]}"; do if [ -e "$file" ]; then found+=("$file"); fi; done

works() {
    result "$(yes_if new_works)" "Pi-hole's own container, $new, answers and blocks"
    result "$(yes_if vault_answers)" "the vault answers on $health"
}
gone() {
    result "$(yes_if closed 53)" "port 53 is closed on this machine's addresses"
    result "$(yes_if closed 8080)" "port 8080 is closed too"
    result "$(yes_if own_lookups)" "this machine still looks up names"
}

works
if [ "${#found[@]}" -eq 0 ]; then
    gone
    [ "$problems" -eq 0 ] || fail "see MISSING above"
    echo "The old Pi-hole is gone already."
    exit 0
fi
echo
echo "To remove:"
printf '  %s\n' "${found[@]}"
# The new one took over what was here on 2026-12-24 at 17:45: 2 block lists, no allowed or refused names. A change since then
# would be lost.
lists=$(docker exec pihole pihole-FTL sqlite3 /etc/pihole/gravity.db \
    'select (select count(*) from adlist), (select count(*) from domainlist)' 2>/dev/null || echo "not known")
[ "$lists" = "2|0" ] || echo "NOTE: block lists | allowed and refused names here: $lists. The new one took over 2|0. If you changed something here
      after 17:45 on 2026-12-24, make the same change in the new one first."
# Only a number, never which devices.
askers=$(docker exec pihole pihole-FTL sqlite3 /etc/pihole/pihole-FTL.db \
    "select count(distinct client) from queries where timestamp > strftime('%s','now') - 600" 2>/dev/null || echo "not known")
echo "WARNING: a device with 192.168.0.110 or 100.109.203.88 set by hand as its DNS server can't look up names after this. Set it to
      automatic first. Devices that asked the old Pi-hole in the last 10 minutes: $askers. This should be 0."
echo
if [ "$apply" = no ]; then
    echo "Nothing was changed."
    exit 3
fi
[ "$problems" -eq 0 ] || fail "see MISSING above. Nothing was changed"
{ : </dev/tty; } 2>/dev/null || fail "the confirmation has to be typed: log in to vault and run it there"
printf 'The old settings and history are deleted for good. Type "%s" to go on: ' "$answer" >/dev/tty
IFS= read -r typed </dev/tty || typed=
[ "$typed" = "$answer" ] || fail "that is not \"$answer\". Nothing was changed"

before=$(state)
if has_container; then
    docker stop pihole >/dev/null
    docker rm pihole >/dev/null
fi
if has_volume; then docker volume rm "$volume" >/dev/null; fi
if has_network; then docker network rm "$network" >/dev/null; fi
mapfile -t old < <(images)
[ "${#old[@]}" -eq 0 ] || docker image rm -f "${old[@]}" >/dev/null
if [ -e /etc/sysctl.d/60-pihole.conf ]; then sysctl -qw net.ipv4.ip_nonlocal_bind=0; fi
rm -rf "${files[@]}"
rmdir /home/krist/VaultServer/services 2>/dev/null || true

works
gone
result "$(yes_if test -z "$(images)")" "its images are gone"
result "$(yes_if test "$(state)" = "$before")" "Docker, its other containers and volumes, PDMLite, Tailscale and the addresses are as before"
[ "$problems" -eq 0 ] || fail "not everything is as it should be"
echo "Done. The old Pi-hole is gone from vault."
