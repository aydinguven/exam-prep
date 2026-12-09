---
id: auto-storage-01
title: Volume group, logical volume, file system and mount on one host
domain: automate
competency: auto-storage
host: cp1
minutes: 25
difficulty: 3
kind: build
snapshot: false
docs:
  - label: community.general.lvol module
    url: https://docs.ansible.com/ansible/latest/collections/community/general/lvol_module.html
  - label: ansible.posix.mount module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/posix/mount_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/auto-storage-01`. The folder holds an `ansible.cfg`, an `inventory` with the groups `storage` and `plain`, and a variable file `vars/disk.yml` that defines `lab_disk`: the empty disk to use on the host in `storage`.

Write a playbook `storage.yml` that brings the host in the group `storage`, and no other host, to this state:

1. A volume group `vg_chromium` exists with the whole disk `lab_disk` as its only physical volume.
2. A logical volume `lv_chromium` of 512 MiB exists in that volume group.
3. The logical volume holds an `xfs` file system.
4. The file system is mounted on `/mnt/chromium`, now and after a reboot.

Take the disk from the variable `lab_disk`. Do not write a device name such as `/dev/sdb` into the playbook: the name is different on other machines. Run the playbook. A second run must report no changes.

## Hints

### Hint 1

Four tasks in the order you would type the commands: `vgcreate`, `lvcreate`, `mkfs.xfs`, then an `/etc/fstab` line plus `mount`. The modules are in two collections: `ansible-doc -l community.general | grep -i -e lvm -e filesystem` and `ansible-doc -l ansible.posix`.

### Hint 2

`community.general.lvg` takes `vg` and `pvs`; `community.general.lvol` takes `vg`, `lv` and `size`; `community.general.filesystem` takes `fstype` and `dev`. The logical volume appears as `/dev/vg_chromium/lv_chromium`.

### Hint 3

`ansible.posix.mount` with `state: mounted` does three things: it creates the mount point, writes the line into `/etc/fstab` and mounts the file system. `state: present` would only write the line.

## Checks

- storage.yml passes the syntax check
- storage.yml uses the variable lab_disk and names no disk itself
- The volume group vg_chromium on w1 has the disk from vars/disk.yml as its physical volume
- The logical volume lv_chromium in vg_chromium is 512 MiB in size
- lv_chromium holds an xfs file system that is mounted on /mnt/chromium
- /etc/fstab on w1 has an xfs entry for /mnt/chromium
- w2 has no volume group vg_chromium and no /mnt/chromium mount

## Solution

`storage.yml`:

```yaml
---
- name: LVM storage on the storage host
  hosts: storage
  vars_files:
    - vars/disk.yml
  tasks:
    - name: Create the volume group on the lab disk
      community.general.lvg:
        vg: vg_chromium
        pvs: "{{ lab_disk }}"
        state: present

    - name: Create the logical volume
      community.general.lvol:
        vg: vg_chromium
        lv: lv_chromium
        size: 512m
        state: present

    - name: Create the file system
      community.general.filesystem:
        fstype: xfs
        dev: /dev/vg_chromium/lv_chromium

    - name: Mount it now and at boot
      ansible.posix.mount:
        path: /mnt/chromium
        src: /dev/vg_chromium/lv_chromium
        fstype: xfs
        opts: defaults
        state: mounted
```

```bash
cd ~/rhce/auto-storage-01
cat vars/disk.yml
ansible-playbook --syntax-check storage.yml
ansible-playbook storage.yml
ansible storage -a "lsblk"
ansible storage -a "findmnt /mnt/chromium"
```

Why it works: `lvg` runs `pvcreate` on the disk and creates the volume group if it is missing; `lvol` creates the logical volume, and a size without `%` is an absolute size, here 512 MiB. `filesystem` formats only a device that has no file system yet, so a second run leaves the data alone. `mount` with `state: mounted` keeps `/etc/fstab` and the running system in step. A logical volume has a stable path, `/dev/<vg>/<lv>`, so it can be used in `/etc/fstab` directly; for a plain partition you would use its UUID. `hosts: storage` keeps the play away from the other node, and the variable file keeps the device name out of the playbook.

Not verified on a real machine: the parameter names of `community.general.lvg`, `lvol` and `filesystem` in the collection version installed on `cp1` (confirm with `ansible-doc`), and that `size: 512m` gives exactly 512.00 MiB in `lvs --units m`. The disk detection in `setup.sh` is this task's own logic (first whole disk on `w1` that does not hold `/`, has no partitions and no signature; no size floor), not the `spare_disk` helper.
