---
id: qa-12
title: Swap partition and a volume group with 8 MiB extents
domain: storage
competency: disk-lvm
host: cp1
minutes: 16
difficulty: 3
kind: build
snapshot: false
---

## Task

On `cp1`, use only the **first empty 10 GB disk** for this task.

1. A GPT partition of **512 MiB** on that disk is used as additional swap space.
2. A second partition of **2 GiB** on that disk holds the volume group `vg_danube`, which has a physical extent size of **8 MiB**.
3. The logical volume `lv_danube` in `vg_danube` has a size of **50 extents**.
4. `lv_danube` holds an **ext4** file system that is mounted at `/mnt/danube`.

The swap space and the mount must be active now and must persist after a reboot.

## Hints

### Hint 1

`lsblk` shows which disk has no partitions. `parted`, `fdisk` and `gdisk` all write GPT. After creating partitions, `lsblk` again; `sudo udevadm settle` if they have not appeared.

### Hint 2

The extent size is a property of the volume group and is set when it is created: `vgcreate -s`. A size in extents is the small `-l` of `lvcreate`, not the capital `-L`.

### Hint 3

Swap in `/etc/fstab`: `UUID=... none swap defaults 0 0`, with the UUID from `blkid` after `mkswap`. `swapon -a` activates every swap line and `mount -a` every mount line, as the boot does: both must run without errors.

## Checks

- A swap partition of 512 MiB on the first empty disk is active
- /etc/fstab activates that swap partition at boot
- Volume group vg_danube sits on a 2 GiB partition of the first empty disk
- vg_danube has a physical extent size of 8 MiB
- Logical volume lv_danube is 50 extents (400 MiB)
- lv_danube holds an ext4 file system mounted at /mnt/danube
- /etc/fstab mounts /mnt/danube at boot

## Solution

```bash
lsblk                                         # the first disk without partitions, for example /dev/sdb
sudo parted -s /dev/sdb mklabel gpt
sudo parted -s /dev/sdb mkpart swap linux-swap 1MiB 513MiB
sudo parted -s /dev/sdb mkpart lvm 513MiB 2561MiB
sudo parted -s /dev/sdb set 2 lvm on
sudo udevadm settle

sudo mkswap /dev/sdb1
echo "UUID=$(sudo blkid -o value -s UUID /dev/sdb1) none swap defaults 0 0" | sudo tee -a /etc/fstab
sudo swapon -a
swapon --show

sudo vgcreate -s 8M vg_danube /dev/sdb2
sudo lvcreate -l 50 -n lv_danube vg_danube
sudo mkfs.ext4 /dev/vg_danube/lv_danube
sudo mkdir -p /mnt/danube
echo '/dev/mapper/vg_danube-lv_danube /mnt/danube ext4 defaults 0 0' | sudo tee -a /etc/fstab
sudo systemctl daemon-reload
sudo mount -a
findmnt /mnt/danube
```

Why it works: a partition name such as `/dev/sdb1` can change between boots, so the swap line uses the UUID that `mkswap` wrote; `swapon -a` reads `/etc/fstab` exactly as the boot does. The extent is the unit a volume group hands out, fixed at `vgcreate -s`; 50 extents of 8 MiB make 400 MiB, which is why the task can only be met with `-l 50` in a group created with the right extent size. The LVM path under `/dev/mapper` is stable, so it is safe in `/etc/fstab` as it is. A wrong line in `/etc/fstab` can stop the next boot, which is why `mount -a` and `swapon -a` are run before any reboot.
