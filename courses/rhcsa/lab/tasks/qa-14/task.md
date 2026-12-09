---
id: qa-14
title: NFS share mounted on demand
domain: filesystems
competency: fs-nfs
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
---

## Task

The file server `w2` exports the directory `/srv/nfs/garonne` over NFS.

On `cp1`:

1. Accessing `/garonne/shared` mounts `w2:/srv/nfs/garonne` there, read-write.
2. The share is mounted on demand: automatically when the path is accessed, and not before.
3. This must work again after a reboot.

## Hints

### Hint 1

The automounter is the service `autofs`. It needs two things: a master map entry that says "this directory is managed by that map file", and the map file that says "this key under the directory is that NFS share". `man 5 auto.master` and `man 5 autofs` describe both; `/etc/auto.misc` is an example of a map.

### Hint 2

Files in `/etc/auto.master.d/` must end in `.autofs`. An entry is `<directory>  <map file>`. Do not create `/garonne/shared` yourself: the automounter creates the key directory when it is used.

### Hint 3

A map line is `<key>  -<options>  <server>:<path>`. The master map is only read when the service starts, and the service must also start at boot.

## Checks

- Accessing /garonne/shared mounts the NFS share /srv/nfs/garonne of w2
- The share is mounted read-write
- The mount is made on demand by an automounter
- The on-demand mount is configured to come back after a reboot

## Solution

```bash
echo '/garonne /etc/auto.garonne' | sudo tee /etc/auto.master.d/garonne.autofs
echo 'shared -rw w2:/srv/nfs/garonne' | sudo tee /etc/auto.garonne
sudo systemctl enable --now autofs
sudo systemctl restart autofs           # needed if it was already running
ls /garonne                             # empty
cat /garonne/shared/garonne.txt         # the access triggers the mount
findmnt /garonne/shared
```

Why it works: `autofs` puts a small placeholder file system on `/garonne` and watches it. When a process looks up the name `shared` there, the automounter finds the key in `/etc/auto.garonne`, mounts the share behind it and lets the process continue; after some idle minutes it unmounts it again. `enable` makes the service start at boot, and the two files under `/etc` are read each time it starts. A line in `/etc/fstab` with the option `x-systemd.automount` reaches the same result with systemd instead of `autofs`, and the checks accept it.

Not verified on a real machine: that `/etc/auto.master` on the RHEL 10 family still contains the line `+dir:/etc/auto.master.d`, which makes the drop-in directory work (if it is missing, put the entry `/garonne /etc/auto.garonne` in `/etc/auto.master` itself); and that `findmnt -t nfs,nfs4 --mountpoint /garonne/shared`, which the checks use, prints the NFS mount when an automount point lies under it.
