#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "/mnt/larch is an NFS mount of w2:/srv/nfs/larch" bash -c '[ "$(findmnt -no SOURCE /mnt/larch)" = w2:/srv/nfs/larch ] && findmnt -no FSTYPE /mnt/larch | grep -qE "^nfs4?$"'
check "The file larch.txt from the server is readable under /mnt/larch" bash -c 'timeout 15 grep -q "larch timber list" /mnt/larch/larch.txt'
check "/etc/fstab mounts the share at boot with the _netdev option" bash -c '[ "$(findmnt --fstab -no SOURCE /mnt/larch)" = w2:/srv/nfs/larch ] && findmnt --fstab -no FSTYPE /mnt/larch | grep -qE "^nfs4?$" && findmnt --fstab -no OPTIONS /mnt/larch | tr "," "\n" | grep -qx _netdev'
