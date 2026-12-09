---
id: disk-part-01
title: Create a GPT partition and mount it at boot by UUID
domain: storage
competency: disk-part
host: cp1
minutes: 10
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Managing storage devices
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/managing_storage_devices/index
---

## Task

The cedar project needs a small data partition on `cp1`. Use the **first empty 10 GB disk** (find it with `lsblk`; it has no partitions).

1. Give the disk a **GPT** partition table.
2. Create one partition of **2 GiB** on it. A difference of up to 10 MiB is accepted.
3. Put an **ext4** file system on the partition.
4. Mount it at `/srv/cedar`.
5. Make the mount come back after a reboot. The line in `/etc/fstab` must identify the file system by its **UUID**, not by a device name.

Do not reboot to test it. `sudo mount -a` must work without errors.

## Hints

### Hint 1

`parted` and `fdisk` both write GPT tables. In `fdisk`, `g` creates a new GPT table, `n` a new partition (answer `+2G` for the last sector) and `w` writes the result.

### Hint 2

After `mkfs.ext4` on the new partition, `sudo blkid` or `lsblk -f` shows the UUID of the file system.

### Hint 3

The `/etc/fstab` line has six fields: `UUID=<the uuid>  /srv/cedar  ext4  defaults  0 0`. Then `sudo systemctl daemon-reload` and `sudo mount -a`.

## Checks

- The first empty disk has a GPT partition table
- A partition of 2 GiB exists on that disk
- The partition holds an ext4 file system
- /srv/cedar is mounted from the partition
- /etc/fstab mounts /srv/cedar by UUID

## Solution

```bash
lsblk                                   # the first disk without partitions, for example /dev/sdb
sudo parted -s /dev/sdb mklabel gpt
sudo parted -s /dev/sdb mkpart cedar ext4 1MiB 2049MiB
sudo udevadm settle
sudo mkfs.ext4 /dev/sdb1
sudo mkdir -p /srv/cedar
sudo blkid -o value -s UUID /dev/sdb1   # copy the UUID
echo "UUID=$(sudo blkid -o value -s UUID /dev/sdb1) /srv/cedar ext4 defaults 0 0" | sudo tee -a /etc/fstab
sudo systemctl daemon-reload
sudo mount -a
findmnt /srv/cedar
```

The same with `fdisk`: `sudo fdisk /dev/sdb`, then `g`, `n`, Enter, Enter, `+2G`, `w`.

Why it works: a GPT table lists partitions by start and end; starting at 1 MiB keeps the partition aligned, and ending at 2049 MiB makes it exactly 2 GiB. The kernel may name the disk differently at the next boot (`/dev/sdb` can become `/dev/sdc`), but the UUID is stored inside the file system, so `UUID=` in `/etc/fstab` always finds it. `mount -a` reads `/etc/fstab` the way the boot does, so it is the test that replaces a reboot.
