---
id: disk-part-03
title: Mount by label and by UUID and delete a leftover partition
domain: storage
competency: disk-part
host: cp1
minutes: 15
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Managing storage devices
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/managing_storage_devices/index
---

## Task

The **first 10 GB extra disk** of `cp1` (find it with `lsblk`) has a GPT partition table and one leftover partition named `spinel` near its end. Keep the partition table; do not create a new one.

1. Create a partition of **1 GiB** with an **ext4** file system whose file system label is `amber`. It must be mounted at `/srv/amber`, also after a reboot, and the persistent mount must identify the file system by its **label**.
2. Create a partition of **2 GiB** with an **XFS** file system. It must be mounted at `/srv/citrine`, also after a reboot, and the persistent mount must identify the file system by its **UUID**.
3. Delete the leftover partition `spinel`. The disk must end up with exactly the two new partitions.

A difference of up to 10 MiB in the sizes is accepted. Do not reboot to test it; `sudo mount -a` must work without errors.

## Hints

### Hint 1

`sudo parted /dev/<disk> print` (or `lsblk -o NAME,SIZE,PARTLABEL,FSTYPE,LABEL`) shows the partitions with their numbers and names. The leftover partition has number 1, so your new ones get 2 and 3. Deleting is by number: look twice before you do it.

### Hint 2

A file system label is given when the file system is made (`mkfs.ext4 -L <label>`) or later with `e2label` (`xfs_admin -L` for XFS). `lsblk -f` shows labels and UUIDs.

### Hint 3

The first field of an `/etc/fstab` line can be `LABEL=<label>` or `UUID=<uuid>` instead of a device name. After editing: `sudo systemctl daemon-reload` and `sudo mount -a`.

## Checks

- The disk has a GPT partition table with exactly two partitions
- A partition of 1 GiB holds an ext4 file system with the label amber
- /srv/amber is mounted from that partition
- /etc/fstab mounts /srv/amber by label
- A partition of 2 GiB holds an XFS file system mounted at /srv/citrine
- /etc/fstab mounts /srv/citrine by UUID
- The leftover partition spinel is gone

## Solution

```bash
lsblk -o NAME,SIZE,PARTLABEL,FSTYPE,LABEL        # the disk, for example /dev/sdb, with sdb1 = spinel
sudo parted /dev/sdb unit MiB print free
sudo parted -s /dev/sdb mkpart amber ext4 1MiB 1025MiB
sudo parted -s /dev/sdb mkpart citrine xfs 1025MiB 3073MiB
sudo parted -s /dev/sdb rm 1                     # the number of spinel, from the print above
sudo udevadm settle
lsblk /dev/sdb                                   # sdb2 and sdb3 remain

sudo mkfs.ext4 -L amber /dev/sdb2
sudo mkfs.xfs /dev/sdb3
sudo mkdir -p /srv/amber /srv/citrine
echo 'LABEL=amber /srv/amber ext4 defaults 0 0' | sudo tee -a /etc/fstab
echo "UUID=$(sudo blkid -o value -s UUID /dev/sdb3) /srv/citrine xfs defaults 0 0" | sudo tee -a /etc/fstab
sudo systemctl daemon-reload
sudo mount -a
findmnt /srv/amber; findmnt /srv/citrine
```

The same with `fdisk /dev/sdb`: `n`, Enter, Enter, `+1G`; `n`, Enter, Enter, `+2G`; `d`, `1`; `w`. Never `g`, which would create a new table.

Why it works: a GPT table lists partitions by start and end, so adding at the free start of the disk and deleting an entry at the end do not disturb each other. Partition numbers are not renumbered when one is deleted, which is why the new partitions stay `2` and `3`. The partition name that `parted` shows (`spinel`, `amber`) is stored in the partition table; the file system label is stored inside the file system and is what `LABEL=` in `/etc/fstab` looks for. Label and UUID both travel with the file system, so both survive a change of the device name between boots. A label is easier to read, but must be unique on the machine; a UUID is unique by construction.

Not verified on a real machine: that the kernel accepts the changed partition table while nothing on the disk is mounted without `partprobe` (run `sudo partprobe /dev/sdb` if `lsblk` still shows the old layout), and that `lsblk` shows the partition name of the leftover partition in the `PARTLABEL` column.
