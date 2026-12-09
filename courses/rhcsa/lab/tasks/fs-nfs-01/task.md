---
id: fs-nfs-01
title: Mount an NFS share at boot
domain: filesystems
competency: fs-nfs
host: cp1
minutes: 8
difficulty: 1
kind: build
snapshot: false
---

## Task

The file server `w2` exports the directory `/srv/nfs/larch` over NFS. Work on `cp1`.

1. Mount the share `w2:/srv/nfs/larch` at `/mnt/larch`. Use the server name `w2`, not its address.
2. Make the mount come back after a reboot through `/etc/fstab`. Because it is a network file system, the line must carry the option `_netdev`.

When you are done, `cat /mnt/larch/larch.txt` shows a line written on the server. Do not reboot to test it; `sudo mount -a` must work without errors.

## Hints

### Hint 1

`showmount -e w2` lists what the server exports. A manual test before touching `/etc/fstab`: `sudo mount -t nfs w2:/srv/nfs/larch /mnt/larch` (the directory must exist).

### Hint 2

The `/etc/fstab` line has the same six fields as for a disk; the device is `server:/path` and the type is `nfs`.

### Hint 3

`w2:/srv/nfs/larch  /mnt/larch  nfs  _netdev  0 0`, then `sudo systemctl daemon-reload` and `sudo mount -a`. The options are described in `man nfs` and `man mount`.

## Checks

- /mnt/larch is an NFS mount of w2:/srv/nfs/larch
- The file larch.txt from the server is readable under /mnt/larch
- /etc/fstab mounts the share at boot with the _netdev option

## Solution

```bash
showmount -e w2
sudo mkdir -p /mnt/larch
echo 'w2:/srv/nfs/larch /mnt/larch nfs _netdev 0 0' | sudo tee -a /etc/fstab
sudo systemctl daemon-reload
sudo mount -a
findmnt /mnt/larch
cat /mnt/larch/larch.txt
```

Why it works: an NFS mount is an ordinary mount whose "device" is `server:/exported/path`; the `mount.nfs` helper from `nfs-utils` does the rest and negotiates NFS version 4.2. At boot, local file systems are mounted before the network is up. `_netdev` marks the line as a network mount, so systemd orders it after the network instead of failing or hanging on it.

Not verified on a real machine: that `showmount -e w2` gets through the firewall of `w2` (the setup opens the `nfs`, `rpc-bind` and `mountd` services for it). The mount itself only needs `nfs`.
