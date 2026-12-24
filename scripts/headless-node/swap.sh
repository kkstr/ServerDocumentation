#!/bin/bash
# On pve. Shuts the vault VM down so that the OptiPlex's old system can run for a few minutes, and starts the VM again as soon as the
# OptiPlex has left 192.168.0.110. If the OptiPlex never appears within 10 minutes, the VM is started again too.
set -u
old=6c:3c:8c:37:a6:f1; say() { echo "$(date +%T) $*"; }
mac() { ip neigh flush to 192.168.0.110 dev vmbr0 2>/dev/null; ping -c1 -W1 192.168.0.110 >/dev/null 2>&1; ip neigh show 192.168.0.110 dev vmbr0 | awk '{print $3}' | grep -E '^..:' ; }
start_vm() { [ -z "$(mac)" ] || { sleep 2; [ -z "$(mac)" ]; } || { say "192.168.0.110 is in use, NOT starting"; return 1; }; qm start 100 && say "vault VM started"; }
say "shutting the vault VM down"
qm shutdown 100 --timeout 120 || { say "it did not shut down, nothing changed"; exit 1; }
say "VM is off. PRESS THE OPTIPLEX'S POWER BUTTON NOW"
seen=no; for _ in $(seq 300); do [ "$(mac)" = "$old" ] && { seen=yes; break; }; sleep 1; done
[ $seen = yes ] || { say "the OptiPlex did not appear"; start_vm; exit 1; }
say "the OptiPlex is on, with its old system"
quiet=0; for _ in $(seq 3600); do
    if [ "$(mac)" = "" ]; then quiet=$((quiet+1)); else quiet=0; fi
    [ $quiet -ge 6 ] && { say "the OptiPlex has left 192.168.0.110"; until start_vm; do sleep 3; done; exit 0; }
    sleep 1
done
say "gave up waiting: the OptiPlex still has 192.168.0.110, the VM stays off"; exit 1
