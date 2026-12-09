---
id: disk-part
title: GPT partitions, swap and mounting at boot
domain: storage
competency: disk-part
order: 1
minutes: 25
---

## The idea

A disk is one long row of blocks. A **partition table** at its start divides it into **partitions**, and each partition can hold a file system or swap space. RHEL 10 uses the **GPT** table type: up to 128 partitions, each with a name, no "extended" or "logical" partitions to think about.

The kernel names disks in the order it finds them (`/dev/sda`, `/dev/vda`, `/dev/nvme0n1`), and that order can change between boots. So the first step is always to look, and anything permanent refers to a file system by its **UUID** or **label**, never by `/dev/sdb1`.

"Non-destructively" in the objectives means: add to what is there. Never create a new partition table on a disk that already has partitions, and never run `mkfs` on a partition that holds data.

## Look before you touch

```bash
lsblk                       # disks, partitions, sizes, mount points
lsblk -f                    # the same with file system type, LABEL and UUID
sudo blkid /dev/sdb1        # UUID and type of one device
sudo parted /dev/sdb unit MiB print free    # the table, with the free space
```

An empty disk shows no children in `lsblk`. In the lab the two empty 10 GB disks may be `/dev/sdb` and `/dev/sdc` or `/dev/vdb` and `/dev/vdc`; the examples below use `/dev/sdb`, for example.

## Create and delete partitions

With `parted`, one command per step (`-s` means do not ask questions):

```bash
sudo parted -s /dev/sdb mklabel gpt                      # new, empty GPT table: destroys an old one
sudo parted -s /dev/sdb mkpart data ext4 1MiB 2049MiB    # name, type hint, start, end: 2 GiB
sudo parted -s /dev/sdb mkpart swap1 linux-swap 2049MiB 2561MiB
sudo udevadm settle                                      # wait until /dev/sdb1 exists
sudo parted /dev/sdb print
sudo parted -s /dev/sdb rm 2                             # delete partition 2
```

Start the first partition at `1MiB` so it is aligned. `mkpart` takes a start and an end, not a size: the end is the start plus the size. The type word (`ext4`, `xfs`, `linux-swap`) only sets a type code. It does not create a file system.

With `fdisk`, which is interactive and writes nothing until `w`:

| Key | Action |
|---|---|
| `p` | print the table |
| `g` | new empty GPT table (only on an empty disk) |
| `n` | new partition: accept number and start, then `+2G` or `+512M` as the end |
| `t` | change the type (`L` lists them) |
| `d` | delete a partition |
| `w` / `q` | write and quit / quit without saving |

If `fdisk` asks whether to remove a signature it found, it is telling you old data was there: read before you answer.

## Mount at boot by UUID or label

`/etc/fstab` lists what is mounted at boot. One line has six fields: device, mount point, type, options, dump (0), fsck order (0).

```bash
sudo mkfs.ext4 -L cedar /dev/sdb1        # -L sets a label while creating
sudo mkdir -p /srv/cedar
sudo blkid -o value -s UUID /dev/sdb1
```

```text
UUID=3f1c0c7e-6d0b-4c57-9a57-0d1c2b7e8a11  /srv/cedar  ext4  defaults  0 0
LABEL=cedar                                /srv/cedar  ext4  defaults  0 0
```

Use one of the two lines, not both. Then test without a reboot:

```bash
sudo systemctl daemon-reload     # systemd rereads /etc/fstab
sudo mount -a                    # mounts everything in fstab that is not mounted yet
findmnt /srv/cedar
sudo findmnt --verify            # checks fstab for mistakes
```

Set or change a label later with `sudo e2label /dev/sdb1 cedar` (ext4), `sudo xfs_admin -L cedar /dev/sdb1` (XFS, unmounted) or `sudo swaplabel -L swap1 /dev/sdb2` (swap). An XFS label holds at most 12 characters.

## Swap

Swap is disk space the kernel uses when memory is full. It has no mount point.

```bash
sudo mkswap /dev/sdb2            # writes the swap signature, prints the UUID
sudo swapon /dev/sdb2            # activate now
swapon --show                    # or: free -h
```

The `/etc/fstab` line uses `none` as mount point and `swap` as type:

```text
UUID=9a1b2c3d-1111-2222-3333-444455556666  none  swap  defaults  0 0
```

`sudo swapon -a` activates every swap line in `/etc/fstab`, which is what the boot does. `sudo swapoff /dev/sdb2` turns one off again.

## Remove cleanly

Work backwards: `umount /srv/cedar` (or `swapoff`), delete the line from `/etc/fstab`, `systemctl daemon-reload`, then `parted -s /dev/sdb rm 1`. A leftover fstab line for a device that no longer exists can stop the next boot.

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| Existing data is gone | `mklabel` or `g` on a disk that had partitions | Only add: `mkpart`, or `n` in `fdisk` |
| `mkfs` says the device does not exist | The kernel has not seen the new partition yet | `sudo udevadm settle`, or `sudo partprobe /dev/sdb` |
| `mount -a` works, mount is gone after boot | The device name changed | Use `UUID=` or `LABEL=` |
| `mount -a` mounts the old state | systemd still has the old fstab | `sudo systemctl daemon-reload` |
| Swap is not active after boot | No fstab line, or `swapon` used only by hand | Add the line, test with `swapon -a` |
| Partition is the wrong size | `mkpart` end taken as a size | End = start + size |

- The UUID changes every time you run `mkfs` or `mkswap` again. Read it after the last one.
- `2G` in `fdisk` means GiB. In `parted`, `GB` is decimal and `GiB` is binary: write `MiB` or `GiB`.

## Find it on the system

- `man parted`, `man fdisk`, `man fstab` (the six fields), `man mkswap`, `man swapon`, `man findmnt`
- `man lsblk` and `man blkid` for the output columns
- `/etc/fstab` itself: the system's own lines are working examples
- Not verified on a real machine: whether `fdisk` on RHEL 10 accepts the alias `swap` after `t`; check this with `man fdisk`, or press `L` and pick "Linux swap".

## Try it

On `cp1`. Check first that the disk you pick is empty and not used by a task in progress.

```bash
lsblk                                         # choose an empty 10 GB disk, for example /dev/sdb
D=/dev/sdb                                    # change this to your disk
sudo parted -s $D mklabel gpt
sudo parted -s $D mkpart try_data ext4 1MiB 513MiB
sudo parted -s $D mkpart try_swap linux-swap 513MiB 769MiB
sudo udevadm settle && lsblk $D
sudo mkfs.ext4 -L try_data ${D}1
sudo mkswap -L try_swap ${D}2
lsblk -f $D
sudo mkdir -p /mnt/try-part
sudo mount LABEL=try_data /mnt/try-part && findmnt /mnt/try-part
sudo swapon ${D}2 && swapon --show

sudo swapoff ${D}2 && sudo umount /mnt/try-part && sudo rmdir /mnt/try-part
sudo wipefs -a ${D}1 ${D}2 && sudo parted -s $D rm 2 && sudo parted -s $D rm 1
sudo wipefs -a $D && lsblk $D
```

Nothing was written to `/etc/fstab` here. Then do the tasks for this topic.
