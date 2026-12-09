---
id: disk-lvm-03
title: Remove a logical volume and take a physical volume out of a volume group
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

On `cp1` the volume group `vg_peridot` is built from the two partitions of the **second 10 GB extra disk**. It holds the logical volumes `lv_iolite` and `lv_tanzanite`; `lv_tanzanite` is mounted at `/srv/tanzanite`. The storage is being cleaned up.

1. Remove the logical volume `lv_tanzanite` completely. Nothing may try to mount it at the next boot.
2. `lv_iolite` and the data on it must stay exactly as they are.
3. `vg_peridot` must use only the **first** partition of the disk. The second partition must no longer be an LVM physical volume. Do not delete the partition itself.

Do not reboot. `sudo mount -a` must work without errors when you are done.

## Hints

### Hint 1

Removal is creation in reverse: first the mount (and its line in `/etc/fstab`), then the logical volume, then the physical volume out of the volume group, then the physical volume label. `sudo pvs`, `sudo vgs` and `sudo lvs` show where you are.

### Hint 2

`lvremove <vg>/<lv>` refuses while the file system is mounted. `sudo pvs -o +pv_used` shows whether a physical volume still holds data: only an empty one can leave the volume group.

### Hint 3

`vgreduce <vg> <device>` takes an empty physical volume out of the group and `pvremove <device>` wipes its LVM label. If the physical volume were not empty, `pvmove <device>` would first move its extents to the others.

## Checks

- The logical volume lv_tanzanite no longer exists
- /srv/tanzanite is not mounted and has no line in /etc/fstab
- lv_iolite is the same logical volume as before
- The data on lv_iolite is unchanged
- vg_peridot consists of the first partition only
- The second partition still exists and is no longer a physical volume

## Solution

```bash
sudo pvs -o +pv_used; sudo lvs vg_peridot; findmnt /srv/tanzanite
sudo umount /srv/tanzanite
sudo sed -i '\#/srv/tanzanite#d' /etc/fstab      # or delete the line in an editor
sudo systemctl daemon-reload
sudo lvremove -y vg_peridot/lv_tanzanite

sudo pvs -o +pv_used                             # the second partition, for example /dev/sdc2, uses 0
sudo vgreduce vg_peridot /dev/sdc2
sudo pvremove /dev/sdc2
sudo pvs; sudo lvs vg_peridot
sudo mount -a
```

Why it works: each layer can only be removed when nothing above it is in use. An `/etc/fstab` line for a device that no longer exists stops the next boot in emergency mode (unless it carries `nofail`), so the line goes first, together with the mount. `lvremove` returns the extents to the volume group and does not touch other logical volumes. `vgreduce` only accepts a physical volume without allocated extents; here both logical volumes were on the first partition, so the second one was empty from the start. `pvremove` erases the LVM label, after which the partition is an ordinary empty partition again.

Not verified on a real machine: that `lvremove` leaves `lv_iolite` with the same LV UUID (it should; the check compares it) and that the check can mount `lv_iolite` read-only for a moment to compare its file while you may have it mounted elsewhere.
