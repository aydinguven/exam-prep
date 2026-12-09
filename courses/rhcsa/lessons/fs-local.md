---
id: fs-local
title: VFAT, ext4 and XFS; extending logical volumes; permission problems
domain: filesystems
competency: fs-local
order: 1
minutes: 25
---

## The idea

A partition or logical volume is only a row of blocks. A **file system** gives it directories and files. **Mounting** attaches a file system to a directory (the mount point), and from then on the files appear there.

Three types are on the exam:

| Type | Create with | Notes |
|---|---|---|
| **XFS** | `mkfs.xfs` | The RHEL default. Can grow, can never shrink. |
| **ext4** | `mkfs.ext4` | Can grow online, shrink only unmounted. |
| **VFAT** | `mkfs.vfat` | The FAT32 of USB sticks and the EFI partition. No owners or modes. |

## Create, mount, unmount

```bash
lsblk -f                                  # what is on each device now
sudo mkfs.xfs /dev/sdb1                   # /dev/sdb1 is an example: look with lsblk first
sudo mkfs.ext4 /dev/sdb2
sudo mkfs.vfat /dev/sdb3                  # from the dosfstools package

sudo mkdir -p /mnt/data
sudo mount /dev/sdb1 /mnt/data            # the type is detected
findmnt /mnt/data                         # source, type, options
df -hT /mnt/data                          # size, used, type
sudo umount /mnt/data                     # by mount point or by device
```

`mkfs` refuses to overwrite an existing file system unless you force it (`mkfs.xfs -f`, `mkfs.ext4 -F`). That refusal is a warning: check `lsblk -f` before forcing.

`umount` fails with "target is busy" while a process uses the file system. The usual cause is a shell, often your own, whose current directory is inside it: `cd /` and try again.

To mount at boot, add a line to `/etc/fstab` with `UUID=` or `LABEL=`, as in the partitions lesson. The type field is `xfs`, `ext4` or `vfat`:

```text
UUID=5C3A-9F21                             /mnt/stick  vfat  defaults,uid=1000,gid=1000,umask=022  0 0
UUID=0b6a2f0e-3a55-4d0e-9c0b-0c1f5a4d7e22  /mnt/data   xfs   defaults                              0 0
```

A VFAT UUID is short (`5C3A-9F21`). VFAT stores no owner and no mode, so `chown` and `chmod` do nothing on it: who owns the files is decided by the mount options `uid=`, `gid=` and `umask=`.

Always finish with `sudo systemctl daemon-reload && sudo mount -a`. An error from `mount -a` now is a machine that stops in emergency mode at the next boot.

## Extend a logical volume

Two things must grow: the logical volume (the container) and the file system inside it. `-r` does both in one command.

```bash
sudo vgs vg_willow                                    # is there free space (VFree)?
sudo lvextend -r -L 1500M /dev/vg_willow/lv_willow    # to exactly 1500 MiB
sudo lvextend -r -L +500M /dev/vg_willow/lv_willow    # 500 MiB more than now
sudo lvextend -r -l +100%FREE /dev/vg_willow/lv_willow   # all free space of the group
df -h /srv/willow
```

The `+` changes the meaning: `-L 1500M` is the new total, `-L +1500M` adds to it. Read the task twice.

Without `-r`, grow the file system yourself:

```bash
sudo xfs_growfs /srv/willow                   # XFS: takes the mount point, must be mounted
sudo resize2fs /dev/vg_willow/lv_willow       # ext4: takes the device
```

If the group has no free space, add a disk to it first: `sudo vgextend vg_willow /dev/sdc`. All of this works while the file system is mounted and in use. Never run `mkfs` to "resize": it creates an empty file system.

## Diagnose permission problems

For every access the kernel picks **one** class and looks only at its three bits: the owner if you are the owner, otherwise the group if you are a member of it, otherwise others. It does this for every directory on the path, then for the file.

On a directory the bits mean something else than on a file:

| Bit | On a file | On a directory |
|---|---|---|
| `r` | read the content | list the names |
| `w` | change the content | create, delete and rename entries |
| `x` | run it | enter it and reach what is inside |

The tools:

```bash
namei -l /srv/team/docs/notes.txt     # owner, group and mode of every step of the path
ls -ld /srv/team/docs                 # one directory itself (-d), not its content
id aspen                              # which groups the user is in
sudo -u aspen cat /srv/team/docs/notes.txt    # test as that user
```

| Symptom | Cause | Fix |
|---|---|---|
| Cannot read a file whose own mode is fine | A directory on the path lacks `x` for the user's class | `chmod g+x dir` (or `o+x`) |
| Cannot create or delete in a directory | No `w` on the directory, or it belongs to another group | `chgrp team dir`, `chmod g+w dir` |
| User is in the group but still denied | The user is the owner, and the owner bits are tighter | Fix the owner bits, or `chown` to another owner |
| Modes are right, still "Permission denied" | An ACL (`+` after the mode in `ls -l`), a read-only mount, or SELinux | `getfacl file`, `findmnt -T file`, `ls -Z file` |

Fix the smallest thing that explains the symptom. `chmod 777` and `chmod -R` on a whole tree make the error go away and fail the task.

## Exam traps

- XFS cannot shrink. Check the number before you press Enter on `lvextend`.
- `xfs_growfs` wants the mount point; `resize2fs` wants the device.
- `lvextend` without `-r` leaves `df` unchanged, and the task counts as not done.
- After `mkfs` the UUID is new. An old `/etc/fstab` line with the previous UUID no longer matches.
- The file system type in `/etc/fstab` must match what `lsblk -f` shows, or the mount fails at boot.

## Find it on the system

- `man mount` (options for every file system; search for "vfat"), `man fstab`, `man umount`
- `man mkfs.xfs`, `man mkfs.ext4`, `man mkfs.vfat`, `man xfs_growfs`, `man resize2fs`
- `man lvextend` (the EXAMPLES section shows `-r` and `+100%FREE`)
- `man chmod`, `man namei`, `man 7 path_resolution` (the exact rules for directories)
- Not verified on a real machine: that `lvextend -r` on RHEL 10 resizes a mounted XFS and ext4 without asking a question; check this with `man lvextend` (options `--resizefs` and `--fs`).

## Try it

On `cp1`. These commands use files instead of a disk, so nothing can be damaged.

```bash
mkdir -p ~/try-fs && cd ~/try-fs
truncate -s 400M xfs.img && truncate -s 100M ext4.img && truncate -s 100M vfat.img
mkfs.xfs -q xfs.img && mkfs.ext4 -q ext4.img && mkfs.vfat vfat.img
sudo blkid ~/try-fs/*.img                     # three types, three kinds of UUID
sudo mkdir -p /mnt/try-fs
sudo mount -o loop,uid=$(id -u) ~/try-fs/vfat.img /mnt/try-fs
findmnt /mnt/try-fs; ls -ld /mnt/try-fs
cd /mnt/try-fs; sudo umount /mnt/try-fs       # fails: target is busy
cd ~; sudo umount /mnt/try-fs && sudo rmdir /mnt/try-fs

mkdir -p ~/try-fs/box/docs && echo hello > ~/try-fs/box/docs/note.txt
chmod 600 ~/try-fs/box/docs                   # r and w, but no x
cat ~/try-fs/box/docs/note.txt                # Permission denied
namei -l ~/try-fs/box/docs/note.txt           # the step without x stands out
chmod u+x ~/try-fs/box/docs && cat ~/try-fs/box/docs/note.txt
rm -rf ~/try-fs
```

Then do the tasks for this topic.
