#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Accessing /garonne/shared mounts the NFS share /srv/nfs/garonne of w2" bash -c 'timeout 20 grep -q "garonne tide table" /garonne/shared/garonne.txt && findmnt -rn -t nfs,nfs4 -o SOURCE --mountpoint /garonne/shared | grep -Eq ":/srv/nfs/garonne/?$"'
check "The share is mounted read-write" bash -c 'timeout 20 ls /garonne/shared >/dev/null && findmnt -rn -t nfs,nfs4 -o OPTIONS --mountpoint /garonne/shared | tr "," "\n" | grep -qx rw'
check "The mount is made on demand by an automounter" bash -c 'findmnt -rn -t autofs -o TARGET | grep -Eqx "/garonne(/shared)?"'
check "The on-demand mount is configured to come back after a reboot" bash -c 'findmnt -rn -t autofs -o TARGET | grep -Eqx "/garonne(/shared)?" && { systemctl is-enabled -q autofs || findmnt --fstab -rn -o OPTIONS /garonne/shared | grep -q "x-systemd.automount"; }'
