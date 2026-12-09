---
id: disk-lvm-01
title: Build a volume group and a mounted logical volume
domain: storage
competency: disk-lvm
host: cp1
minutes: 12
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configuring and managing logical volumes
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/configuring_and_managing_logical_volumes/index
---

## Task

The reporting team needs its own storage on `cp1`. Use the **first empty 10 GB disk** (find it with `lsblk`; it has no partitions).

1. Create a volume group named `vg_reports` on that disk.
2. Create a logical volume named `lv_reports` of **2 GiB** in it.
3. Put an **XFS** file system on the logical volume.
4. Mount it at `/srv/reports`, and make the mount come back after a reboot.

Do not reboot to test it. `sudo mount -a` must work without errors.

## Hints

### Hint 1

Three layers, bottom up: physical volume (the disk), volume group (a pool), logical volume (what you format). `pvcreate`, `vgcreate`, `lvcreate`.

### Hint 2

`lvcreate -L 2G -n <lv> <vg>`. The device appears as `/dev/<vg>/<lv>` and as `/dev/mapper/<vg>-<lv>`.

### Hint 3

A line in `/etc/fstab` makes the mount permanent: device, mount point, type, options, two numbers. After editing, `sudo systemctl daemon-reload` and `sudo mount -a` test the line without a reboot.

## Checks

- Volume group vg_reports exists on one of the empty disks
- Logical volume lv_reports is 2 GiB
- lv_reports holds an XFS file system
- /srv/reports is mounted from lv_reports
- /etc/fstab mounts /srv/reports at boot

## Solution

```bash
lsblk                                   # the first disk without partitions, for example /dev/sdb
sudo pvcreate /dev/sdb
sudo vgcreate vg_reports /dev/sdb
sudo lvcreate -L 2G -n lv_reports vg_reports
sudo mkfs.xfs /dev/vg_reports/lv_reports
sudo mkdir -p /srv/reports
echo '/dev/mapper/vg_reports-lv_reports /srv/reports xfs defaults 0 0' | sudo tee -a /etc/fstab
sudo systemctl daemon-reload
sudo mount -a
df -h /srv/reports
```

Why it works: LVM puts a pool (the volume group) between disks and file systems, so a logical volume can later grow without moving data. `vgcreate` on a whole disk creates the physical volume for you, so `pvcreate` is optional. An LVM device path is stable across reboots, which is why it is safe in `/etc/fstab`; for a plain partition you would use `UUID=` from `blkid` instead, because `/dev/sdb1` can change. `mount -a` reads `/etc/fstab` the way the boot does, so an error now is an error you would otherwise meet as a machine that does not boot.
