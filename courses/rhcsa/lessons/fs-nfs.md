---
id: fs-nfs
title: NFS mounts and autofs
domain: filesystems
competency: fs-nfs
order: 2
minutes: 20
---

## The idea

**NFS** (Network File System) lets a server share a directory, called an **export**, and lets other machines mount it as if it were a local disk. On the exam you are the client: the server is ready, and you mount what it offers. RHEL 10 clients speak NFS version 4.2 by default. The client tools are in the `nfs-utils` package.

There are two ways to mount a share so that it survives a reboot:

- **`/etc/fstab`**: mounted at boot and kept mounted.
- **autofs** (the automounter): mounted at the moment somebody enters the directory, and unmounted again after it has been idle.

A task names one of the two. Do not use both for the same share.

In the lab the file server is `w2`.

## Mount by hand

The "device" of an NFS mount is `server:/exported/path`.

```bash
showmount -e w2                          # what the server exports (may be blocked, see traps)
sudo mkdir -p /mnt/larch
sudo mount -t nfs w2:/srv/nfs/larch /mnt/larch
findmnt /mnt/larch                       # FSTYPE shows nfs4
sudo umount /mnt/larch
```

Options go after `-o`, for example `-o ro` (read-only), `-o rw,sync`, or `-o nfsvers=4.2` to demand a version.

## Mount at boot

```text
w2:/srv/nfs/larch  /mnt/larch  nfs  _netdev  0 0
```

```bash
sudo systemctl daemon-reload
sudo mount -a
findmnt /mnt/larch
```

The type field is `nfs`. `_netdev` tells systemd that this line needs the network, so it is mounted after the network is up instead of blocking the boot. Add more options with commas: `_netdev,ro`.

There is no UUID for a network share: the server name and path are the identity.

## autofs: the parts

The `autofs` service reads a **master map**, which says "this directory is managed by that map file". The map file says what to mount.

| File | Content |
|---|---|
| `/etc/auto.master` | The master map. Leave it alone and use a drop-in. |
| `/etc/auto.master.d/NAME.autofs` | Your master map entries. The name must end in `.autofs`. |
| `/etc/auto.NAME` | A map file. The name is free; the master entry points at it. |

### Indirect map

One directory is managed by autofs, and each **key** in the map becomes a subdirectory of it.

```bash
echo '/alder /etc/auto.alder' | sudo tee /etc/auto.master.d/alder.autofs
echo 'shared -rw w2:/srv/nfs/alder' | sudo tee /etc/auto.alder
sudo systemctl enable --now autofs
sudo systemctl restart autofs            # the master map is only read at start
ls /alder                                # empty
ls /alder/shared                         # the access mounts it
```

A map line is: key, options starting with `-`, location. autofs creates `/alder` itself. Do not create `/alder/shared`.

### Wildcard map

One line for many subdirectories. `*` matches any key, and `&` is replaced by that key:

```text
* -rw w2:/srv/nfs/home/&
```

With the master entry `/rhome /etc/auto.rhome`, entering `/rhome/anna` mounts `w2:/srv/nfs/home/anna`. This is the classic way to automount home directories.

### Direct map

The master entry uses `/-` as the directory, and the keys in the map are full paths:

```bash
echo '/- /etc/auto.direct' | sudo tee /etc/auto.master.d/direct.autofs
echo '/data/reports -ro w2:/srv/nfs/reports' | sudo tee /etc/auto.direct
sudo systemctl restart autofs
```

Use a direct map when the task gives one exact mount point that does not share a parent with other automounts.

### Check it

```bash
systemctl is-enabled autofs; systemctl is-active autofs
findmnt -t autofs                        # the directories autofs manages
cd /alder/shared && findmnt -T .         # now an nfs4 mount is there
```

An idle share is unmounted after the timeout (`timeout` in `/etc/autofs.conf`, 300 seconds unless changed).

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| `ls /alder` is empty | Normal: indirect keys appear only when accessed | `ls /alder/shared` |
| "No such file or directory" on the key | Typo in the map, or autofs not restarted after a master map change | Fix the file, `systemctl restart autofs` |
| Works now, gone after reboot | `autofs` started but not enabled | `systemctl enable --now autofs` |
| Drop-in is ignored | File name does not end in `.autofs` | Rename it |
| Boot hangs on an NFS line in fstab | `_netdev` missing, or the server name is wrong | Add `_netdev`, test with `mount -a` |
| "access denied by server" | Wrong path, or the export is not for this client | `showmount -e server`, compare the path letter by letter |
| Mounted, but root cannot write | The server maps root to an unprivileged user (root squash) | Nothing to fix on the client: test as the user the task names |
| `showmount` hangs or fails, `mount` works | The server's firewall allows `nfs` but not `mountd` and `rpc-bind` | Ignore `showmount` and mount directly |

- Map options start with a dash: `-rw`, `-ro,sync`. Without the dash the word is read as the location.
- If a mount point is already used by an fstab mount, autofs cannot manage it. Remove the fstab line and unmount first.
- For home directories on NFS, SELinux needs the Boolean `use_nfs_home_dirs` on: `sudo setsebool -P use_nfs_home_dirs on`.
- Changes to a map file (not the master map) are picked up without a restart; when unsure, restart.

## Find it on the system

- `man 5 auto.master` (master map format, `/-`, the `+dir:` include)
- `man 5 autofs` (map file format, `*` and `&`, with examples)
- `man 5 nfs` (mount options), `man mount.nfs`, `man showmount`
- `/etc/auto.master` and `/etc/auto.misc` are commented examples of both formats.
- Not verified on a real machine: that `/etc/auto.master` on RHEL 10 still contains the line `+dir:/etc/auto.master.d`, which makes the drop-in directory work. Look with `grep dir: /etc/auto.master`, and check this with `man 5 auto.master`. If the line is missing, put your entry in `/etc/auto.master` itself.

## Try it

On `cp1`. This only reads the configuration and makes one temporary mount if `w2` exports something.

```bash
rpm -q nfs-utils autofs
showmount -e w2                          # the exports of the file server, if any exist yet
grep -v '^#' /etc/auto.master            # look for +dir:/etc/auto.master.d
cat /etc/auto.misc                       # example map lines
ls /etc/auto.master.d/
systemctl is-enabled autofs; systemctl is-active autofs
findmnt -t nfs,nfs4,autofs               # what is mounted or managed now
grep -n timeout /etc/autofs.conf
man 5 autofs | grep -n -A6 'EXAMPLE'
```

If `showmount` lists a share, mount it by hand on a directory of your own and remove it again:

```bash
sudo mkdir -p /mnt/try-nfs
sudo mount -t nfs w2:/srv/nfs/SHARE /mnt/try-nfs     # replace SHARE with a listed path
findmnt /mnt/try-nfs
sudo umount /mnt/try-nfs; sudo rmdir /mnt/try-nfs
```

Then do the tasks for this topic.
