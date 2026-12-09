---
id: qa-13
title: Extend a logical volume and add a VFAT file system
domain: filesystems
competency: fs-local
host: cp1
minutes: 14
difficulty: 2
kind: build
snapshot: false
---

## Task

On `cp1`, the **second empty 10 GB disk** holds the volume group `vg_nile`. Its logical volume `lv_nile` (1 GiB, XFS) is mounted at `/srv/nile` and contains the file `ledger.dat`. Work only inside `vg_nile`.

1. `lv_nile` has a size of **3 GiB**, and its file system fills it. The file `/srv/nile/ledger.dat` is unchanged.
2. The logical volume `lv_congo` in `vg_nile` has a size of **512 MiB**.
3. `lv_congo` holds a **VFAT** file system that is mounted at `/srv/congo`.

The mount of `/srv/congo` must be active now and must persist after a reboot.

## Hints

### Hint 1

`sudo vgs` shows the free space in `vg_nile`; `sudo lvs` shows the volumes. Growing a volume and growing the file system in it are two steps, unless you ask `lvextend` to do both.

### Hint 2

`lvextend -L 3G` sets the size to 3 GiB (`-L +3G` would add 3 GiB). The option `-r` resizes the file system too. On its own, XFS is grown with `xfs_growfs <mount point>` while mounted.

### Hint 3

`mkfs.vfat` makes the file system. In `/etc/fstab` the type is `vfat`. `sudo mount -a` must run without errors before any reboot.

## Checks

- Logical volume lv_nile is 3 GiB
- The XFS file system on /srv/nile fills the extended volume and ledger.dat is unchanged
- Logical volume lv_congo in vg_nile is 512 MiB
- lv_congo holds a VFAT file system mounted at /srv/congo
- /etc/fstab mounts /srv/congo at boot

## Solution

```bash
sudo vgs vg_nile
sudo lvextend -r -L 3G /dev/vg_nile/lv_nile
df -h /srv/nile

sudo lvcreate -L 512M -n lv_congo vg_nile
sudo mkfs.vfat /dev/vg_nile/lv_congo
sudo mkdir -p /srv/congo
echo '/dev/mapper/vg_nile-lv_congo /srv/congo vfat defaults 0 0' | sudo tee -a /etc/fstab
sudo systemctl daemon-reload
sudo mount -a
findmnt /srv/congo
```

Without `-r`, the two steps are `sudo lvextend -L 3G /dev/vg_nile/lv_nile` and `sudo xfs_growfs /srv/nile`.

Why it works: a logical volume is only a container; after `lvextend` the block device is larger but the file system inside still has its old size until it is grown. `-r` (`--resizefs`) runs the right tool for the file system found: `xfs_growfs` for XFS, `resize2fs` for ext4. XFS grows while mounted and can never shrink, and growing keeps the data, which recreating the file system would not. VFAT has no owners or permission bits, so it needs no more than the type `vfat` in `/etc/fstab`.
