---
id: disk-part-02
title: Add a swap partition without disturbing existing data
domain: storage
competency: disk-part
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Managing storage devices
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/managing_storage_devices/index
---

## Task

`cp1` needs more swap space. The **second 10 GB extra disk** already has a GPT partition table and one partition, which holds data and is mounted at `/srv/maple`. Find the disk with `lsblk`.

1. Add a second partition of **512 MiB** to that disk. A difference of up to 12 MiB is accepted.
2. Make it **swap space** and activate it now.
3. Make the swap space come back after a reboot.

The existing partition must stay as it is: still mounted at `/srv/maple`, with the file `/srv/maple/stock.txt` unchanged. Do not create a new partition table and do not reboot.

## Hints

### Hint 1

Adding a partition to a disk that is in use is safe as long as you only add: in `fdisk` use `n` and `w`, never `g` or `o`. With `parted`, use `mkpart` only, never `mklabel`.

### Hint 2

Swap needs a signature just as a file system does: `mkswap` writes it, `swapon` activates it, `swapon --show` lists what is active.

### Hint 3

The `/etc/fstab` line for swap has `none` (or `swap`) as mount point and `swap` as type: `UUID=<uuid>  none  swap  defaults  0 0`. Test it with `sudo swapoff <partition>` followed by `sudo swapon -a`.

## Checks

- The second disk still has its GPT partition table
- A swap partition of 512 MiB exists on the second disk
- The swap partition is active
- /etc/fstab activates the swap partition at boot
- /srv/maple is still mounted from the first partition with its data intact

## Solution

```bash
lsblk                                   # the disk that carries /srv/maple, for example /dev/sdc
sudo parted /dev/sdc unit MiB print free    # free space starts at 1025 MiB
sudo parted -s /dev/sdc mkpart maple_swap linux-swap 1025MiB 1537MiB
sudo udevadm settle
sudo mkswap /dev/sdc2
echo "UUID=$(sudo blkid -o value -s UUID /dev/sdc2) none swap defaults 0 0" | sudo tee -a /etc/fstab
sudo systemctl daemon-reload
sudo swapon -a
swapon --show
```

The same with `fdisk`: `sudo fdisk /dev/sdc`, then `n`, Enter, Enter, `+512M`, `t`, `2`, `swap`, `w`.

Why it works: a GPT table has room for 128 partitions, and adding an entry does not touch the others, so the mounted partition and its data are not affected. `mkswap` writes a swap signature with its own UUID, `swapon -a` activates every swap line of `/etc/fstab`, which is exactly what happens at boot. Using `UUID=` keeps the line valid if the disk gets another device name.

Not verified on a real machine: that `fdisk` on RHEL 10 offers the alias `swap` after `t`; if it does not, `L` lists the types and "Linux swap" is number 19.
