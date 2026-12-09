---
id: fs-local-01
title: Extend a nearly full logical volume and its file system online
domain: filesystems
competency: fs-local
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Managing file systems
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/managing_file_systems/index
---

## Task

On `cp1` the file system mounted at `/srv/willow` is nearly full. It is an XFS file system on the logical volume `lv_willow` in the volume group `vg_willow`, which has plenty of free space.

1. Extend the logical volume `lv_willow` to exactly **1500 MiB**.
2. Grow the file system so that it uses the whole logical volume.

The file system must stay mounted the whole time, and the files in it must not be lost: do not unmount it, and do not create a new file system.

## Hints

### Hint 1

`df -h /srv/willow` shows how full the file system is; `sudo lvs` and `sudo vgs` show the size of the volume and the free space in the group.

### Hint 2

`lvextend -L 1500M` sets a size; `lvextend -L +1500M` would add that much. Only the first one gives exactly 1500 MiB.

### Hint 3

A larger volume does not make the file system larger. Either let LVM do both with `lvextend -r`, or grow the file system afterwards: `xfs_growfs <mount point>` for XFS, `resize2fs <device>` for ext4.

## Checks

- Logical volume lv_willow is 1500 MiB
- The file system on /srv/willow has grown to fill the logical volume
- It is still the same XFS file system, mounted from lv_willow
- The existing data is intact
- /etc/fstab still mounts /srv/willow at boot

## Solution

```bash
df -h /srv/willow
sudo vgs vg_willow
sudo lvextend -r -L 1500M /dev/vg_willow/lv_willow
df -h /srv/willow
```

In two steps instead of `-r`:

```bash
sudo lvextend -L 1500M /dev/vg_willow/lv_willow
sudo xfs_growfs /srv/willow
```

Why it works: the logical volume is the container and the file system is what fills it, so both must grow. `lvextend` takes more extents from the volume group; `-r` (`--resizefs`) then calls the right tool for the file system on it. XFS can only be grown while it is mounted, which is why `xfs_growfs` takes the mount point; ext4 grows online too, with `resize2fs` on the device. XFS can never shrink, so check the size before you press Enter.
