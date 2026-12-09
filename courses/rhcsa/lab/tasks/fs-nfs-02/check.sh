#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "autofs is enabled and running" bash -c 'systemctl is-enabled -q autofs && systemctl is-active -q autofs'
check "/alder is managed by the automounter" bash -c '[ "$(findmnt -no FSTYPE --mountpoint /alder)" = autofs ]'
check "Accessing /alder/shared mounts w2:/srv/nfs/alder with its content" bash -c 'timeout 20 grep -q "alder planting plan" /alder/shared/alder.txt && [ "$(findmnt -no SOURCE /alder/shared)" = w2:/srv/nfs/alder ] && findmnt -no FSTYPE /alder/shared | grep -qE "^nfs4?$"'
check "The share is not in /etc/fstab" bash -c '! grep -v "^[[:space:]]*#" /etc/fstab | grep -q "/srv/nfs/alder"'
