---
id: disk-lvm-02
title: Grow a volume group and create a logical volume sized in extents
domain: storage
competency: disk-lvm
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configuring and managing logical volumes
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/configuring_and_managing_logical_volumes/index
---

## Task

On `cp1` the volume group `vg_birch` lives on the first 10 GB extra disk and already holds the logical volume `lv_birch_base`. A new logical volume is needed that is larger than the space left in the group.

1. Create a logical volume named `lv_birch_wide` in `vg_birch` with a size of exactly **1500 extents**.
2. To make room, add the **second empty 10 GB disk** to `vg_birch` (find it with `lsblk`; it has no partitions).

Do not remove or resize `lv_birch_base`, and do not recreate the volume group: its extent size must stay as it is.

## Hints

### Hint 1

`sudo vgs` and `sudo vgdisplay vg_birch` show the extent size ("PE Size") and how many extents are free. Multiply: is there room for 1500?

### Hint 2

A volume group grows by adding a physical volume to it: `vgextend <vg> <disk>`. It creates the physical volume for you.

### Hint 3

`lvcreate` takes a size in bytes with `-L` (uppercase) and a number of extents with `-l` (lowercase): `lvcreate -l 1500 -n <lv> <vg>`.

## Checks

- Volume group vg_birch contains both extra disks
- vg_birch still uses 8 MiB extents
- Logical volume lv_birch_wide is exactly 1500 extents
- Logical volume lv_birch_base still exists with its 50 extents

## Solution

```bash
sudo vgs -o +vg_extent_size,vg_free_count vg_birch    # 8 MiB extents, about 1229 free: not enough
lsblk                                   # the second disk without partitions, for example /dev/sdc
sudo vgextend vg_birch /dev/sdc
sudo lvcreate -l 1500 -n lv_birch_wide vg_birch
sudo lvs -o +seg_size_pe vg_birch
```

Why it works: a volume group is divided into extents of one fixed size, chosen when the group is created (here 8 MiB, not the default 4 MiB), and every logical volume is a whole number of them. 1500 extents of 8 MiB are 12000 MiB, more than one 10 GB disk holds, so the group needs a second physical volume first. `vgextend` adds the disk to the pool without touching existing volumes, and `lvcreate -l` then allocates extents from both disks.
