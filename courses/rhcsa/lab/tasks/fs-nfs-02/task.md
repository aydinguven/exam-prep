---
id: fs-nfs-02
title: Mount an NFS share on demand with autofs
domain: filesystems
competency: fs-nfs
host: cp1
minutes: 12
difficulty: 2
kind: build
snapshot: false
---

## Task

The file server `w2` exports the directory `/srv/nfs/alder` over NFS. On `cp1` it must be mounted only when somebody uses it.

1. Configure the automounter so that accessing `/alder/shared` mounts `w2:/srv/nfs/alder` read-write. Use an **indirect map**: `/alder` is the directory the automounter manages, `shared` is the key.
2. Put the master map entry in the file `/etc/auto.master.d/alder.autofs` and the map itself in `/etc/auto.alder`.
3. The `autofs` service must be running now and start at boot.

Do not add the share to `/etc/fstab`. When you are done, `cat /alder/shared/alder.txt` shows a line written on the server, although `ls /alder` was empty a moment before.

## Hints

### Hint 1

Two files. The master map says "this directory is managed by that map file". The map file says "this key under the directory is that NFS share". `man 5 auto.master` and `man 5 autofs` describe both; `/etc/auto.misc` is an example of a map.

### Hint 2

Files in `/etc/auto.master.d/` must end in `.autofs`. An entry is `<directory>  <map file>`. Do not create `/alder/shared` yourself: the automounter creates the key directory when it is used.

### Hint 3

A map line is `<key>  -<options>  <server>:<path>`, for example `shared -rw w2:/srv/nfs/alder`. After changing the master map, restart the service: `sudo systemctl restart autofs`.

## Checks

- autofs is enabled and running
- /alder is managed by the automounter
- Accessing /alder/shared mounts w2:/srv/nfs/alder with its content
- The share is not in /etc/fstab

## Solution

```bash
echo '/alder /etc/auto.alder' | sudo tee /etc/auto.master.d/alder.autofs
echo 'shared -rw w2:/srv/nfs/alder' | sudo tee /etc/auto.alder
sudo systemctl enable --now autofs
sudo systemctl restart autofs           # needed if it was already running
ls /alder                               # empty
cat /alder/shared/alder.txt             # the access triggers the mount
findmnt /alder/shared
```

Why it works: `autofs` puts a small placeholder file system on `/alder` and watches it. When a process looks up the name `shared` there, the automounter finds the key in `/etc/auto.alder`, mounts the share behind it and lets the process continue; after some idle minutes it unmounts it again. An indirect map manages all keys under one directory, which the automounter creates itself. A direct map (master entry `/-`) would instead list full paths. The master map is only read when the service starts, so a change there needs a restart.

Not verified on a real machine: that `/etc/auto.master` on the RHEL 10 family still contains the line `+dir:/etc/auto.master.d`, which makes the drop-in directory work. If it is missing, put the entry `/alder /etc/auto.alder` in `/etc/auto.master` itself.
