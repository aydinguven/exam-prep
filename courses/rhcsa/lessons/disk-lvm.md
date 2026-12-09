---
id: disk-lvm
title: Physical volumes, volume groups and logical volumes
domain: storage
competency: disk-lvm
order: 2
minutes: 25
---

## The idea

A partition has a fixed size and sits on one disk. **LVM** (Logical Volume Manager) puts a pool between the disks and the file systems, so that space can be handed out and extended later without moving data.

Three layers, always in this order:

| Layer | What it is | Commands start with |
|---|---|---|
| **Physical volume** (PV) | A disk or partition given to LVM | `pv` |
| **Volume group** (VG) | The pool: one or more PVs added together | `vg` |
| **Logical volume** (LV) | A slice of the pool, used like a partition | `lv` |

A volume group is cut into **extents** of one fixed size (4 MiB unless you choose another when creating the group). Every logical volume is a whole number of extents.

A logical volume appears under two names that mean the same device: `/dev/vg_name/lv_name` and `/dev/mapper/vg_name-lv_name`. Both are stable across reboots, so either is safe in `/etc/fstab`.

## Look first

```bash
lsblk                 # which disks are empty, for example /dev/sdb
sudo pvs              # physical volumes, their group, free space
sudo vgs              # volume groups: size and free space
sudo lvs              # logical volumes and their sizes
sudo vgdisplay vg_reports     # long form: PE Size, Total PE, Free PE
```

`pvs`, `vgs` and `lvs` are the short forms and enough for almost everything. `pvdisplay`, `vgdisplay` and `lvdisplay` show every detail.

## Build the stack

```bash
sudo pvcreate /dev/sdb                         # make the disk a physical volume
sudo vgcreate vg_reports /dev/sdb              # the pool
sudo lvcreate -L 2G -n lv_reports vg_reports   # a 2 GiB logical volume
sudo mkfs.xfs /dev/vg_reports/lv_reports
sudo mkdir -p /srv/reports
echo '/dev/mapper/vg_reports-lv_reports /srv/reports xfs defaults 0 0' | sudo tee -a /etc/fstab
sudo systemctl daemon-reload && sudo mount -a
```

`vgcreate` runs `pvcreate` for you if the device is not a physical volume yet. A partition works as well as a whole disk: create it first (`parted -s /dev/sdb mkpart pv1 1MiB 4097MiB`, then `parted -s /dev/sdb set 1 lvm on`) and use `/dev/sdb1`.

## Sizes: -L and -l

This is where points are lost. Read whether the task gives a size or a number of extents.

```bash
sudo lvcreate -L 800M -n lv_a vg_reports        # -L: a size (M, G are MiB, GiB)
sudo lvcreate -l 200 -n lv_b vg_reports         # -l: 200 extents
sudo lvcreate -l 100%FREE -n lv_c vg_reports    # all the space that is left
sudo lvcreate -l 50%VG -n lv_d vg_reports       # half of the group
```

If a task asks for a specific extent size, it must be set when the group is created, and it cannot be changed afterwards without recreating the group:

```bash
sudo vgcreate -s 8M vg_birch /dev/sdb           # 8 MiB extents
sudo vgs -o +vg_extent_size,vg_free_count vg_birch
```

"20 extents of 8 MiB" is then `lvcreate -l 20`, which gives 160 MiB. A size given with `-L` that is not a multiple of the extent size is rounded up.

## Grow and shrink the pool

```bash
sudo vgextend vg_reports /dev/sdc       # add a second disk to the group
sudo pvmove /dev/sdc                    # move its data to other PVs (needs room there)
sudo vgreduce vg_reports /dev/sdc       # take an empty PV out of the group
```

`vgextend` does not touch existing logical volumes. Extending a logical volume and its file system is in the file systems lesson (`lvextend -r`).

## Swap on a logical volume

A logical volume can hold swap instead of a file system:

```bash
sudo lvcreate -L 512M -n lv_swap vg_reports
sudo mkswap /dev/vg_reports/lv_swap
echo '/dev/mapper/vg_reports-lv_swap none swap defaults 0 0' | sudo tee -a /etc/fstab
sudo swapon -a && swapon --show
```

## Remove

Take the stack down from the top: file system, logical volume, volume group, physical volume.

```bash
sudo umount /srv/reports                 # and delete its line from /etc/fstab
sudo lvremove vg_reports/lv_reports      # asks for confirmation; -y answers yes
sudo vgremove vg_reports
sudo pvremove /dev/sdb
```

`lvremove` destroys the data on that volume. `vgremove` on a group that still has logical volumes asks whether to remove them too: answer only when you are sure.

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| LV is 200 MiB instead of 200 extents | `-L 200` used where `-l 200` was asked | Remove and recreate with `-l` |
| "Volume group has insufficient free space" | The pool is full | `vgextend` with another disk or partition, or a smaller size |
| Extent size is wrong | Group was created without `-s` | `vgremove`, then `vgcreate -s 8M ...` (only if the group is yours to recreate) |
| `pvcreate` refuses: "device is partitioned" or has a signature | Old data on the disk | Check with `lsblk -f` that it is really the empty disk, then `wipefs -a` |
| Machine does not boot after removing an LV | Its line is still in `/etc/fstab` | Delete the line first, then `systemctl daemon-reload` |
| `mount` cannot find the file system | No `mkfs` was run on the LV | A new LV is empty: `mkfs.xfs` or `mkfs.ext4` |

- `lvcreate` may ask "Wipe it? [y/n]" when it finds an old signature inside the new volume. On a volume you are creating, `y` is right.
- Names matter: checks look for the exact group and volume name. `lvrename vg old new` and `vgrename old new` fix a typo without losing data.
- RHEL 10 can limit LVM to the devices listed in `/etc/lvm/devices/system.devices`; `pvcreate` and `vgcreate` add a new device there themselves. Not verified on the lab image; check this with `man lvmdevices` if a physical volume is not seen.

## Find it on the system

- `man lvm` lists every command. `man lvcreate`, `man vgcreate`, `man vgextend`, `man lvremove` each end with an EXAMPLES section.
- `sudo lvcreate --help` prints the options in a few lines: quicker than the man page for `-L` against `-l`.
- `man lvmreport` explains the `-o` columns of `pvs`, `vgs` and `lvs`.

## Try it

On `cp1`. Check first that the disk you pick is empty and not used by a task in progress.

```bash
lsblk                                         # choose an empty 10 GB disk, for example /dev/sdb
D=/dev/sdb                                    # change this to your disk
sudo vgcreate -s 8M vg_try $D
sudo vgs -o +vg_extent_size,vg_free_count vg_try
sudo lvcreate -L 400M -n lv_try_size vg_try
sudo lvcreate -l 25 -n lv_try_ext vg_try       # 25 x 8 MiB = 200 MiB
sudo lvs vg_try
ls -l /dev/vg_try/ /dev/mapper/ | grep try
sudo mkfs.xfs /dev/vg_try/lv_try_size
sudo mkdir -p /mnt/try-lvm && sudo mount /dev/vg_try/lv_try_size /mnt/try-lvm
df -h /mnt/try-lvm

sudo umount /mnt/try-lvm && sudo rmdir /mnt/try-lvm
sudo lvremove -y vg_try/lv_try_size vg_try/lv_try_ext
sudo vgremove vg_try && sudo pvremove $D
sudo pvs; lsblk $D
```

Then do the tasks for this topic.
