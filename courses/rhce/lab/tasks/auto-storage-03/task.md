---
id: auto-storage-03
title: Partition a disk, create a file system and mount it by UUID
domain: automate
competency: auto-storage
host: cp1
minutes: 20
difficulty: 2
kind: build
snapshot: false
docs:
  - label: community.general.parted module
    url: https://docs.ansible.com/ansible/latest/collections/community/general/parted_module.html
  - label: ansible.posix.mount module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/posix/mount_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/auto-storage-03`. The folder holds an `ansible.cfg`, an `inventory` with the groups `partitioned` and `untouched`, and the variable file `vars/disk.yml`. It defines `cardamom_disk`, an empty disk on the host in `partitioned`, and `cardamom_part`, the device name the first partition of that disk will have.

Create the playbook `partition.yml`. On the hosts in `partitioned`, and on no other host, it gives this result:

1. The disk `cardamom_disk` has a GPT partition table with one partition: number 1, named `cardamom`, from 1 MiB to 1025 MiB.
2. The partition holds an `ext4` file system.
3. The file system is mounted on `/mnt/cardamom`, now and after a reboot. The entry in `/etc/fstab` identifies it by its UUID, not by a device name.

Take the devices from the variables: the playbook contains no device name. Run the playbook. A second run must report no changes.

## Hints

### Hint 1

Three steps, as on the command line: `parted`, `mkfs.ext4`, then an `/etc/fstab` line and `mount`. The modules are `community.general.parted`, `community.general.filesystem` and `ansible.posix.mount`; `ansible-doc community.general.parted` ends with examples.

### Hint 2

`parted` takes `device`, `label: gpt`, `number: 1`, `state: present`, `part_start` and `part_end` (sizes with a unit, such as `1MiB`), and `name` for the partition name that only GPT has. The file system goes on the partition (`cardamom_part`), not on the disk.

### Hint 3

The UUID exists only after the file system was made, so the playbook has to ask for it: run `blkid -s UUID -o value <partition>` with `ansible.builtin.command`, `register` the result, set `changed_when: false`, and use `src: "UUID={{ result.stdout }}"` in the mount task.

## Checks

- partition.yml passes the syntax check
- partition.yml uses the variables from vars/disk.yml and names no device itself
- The disk on w1 has a GPT partition table with exactly one partition
- Partition 1 is named cardamom and is 1 GiB in size
- The partition holds an ext4 file system that is mounted on /mnt/cardamom
- /etc/fstab on w1 mounts /mnt/cardamom as ext4 by the UUID of the partition
- w2 has no /mnt/cardamom mount and no fstab entry for it

## Solution

`partition.yml`:

```yaml
---
- name: Partition, file system and mount by UUID
  hosts: partitioned
  vars_files:
    - vars/disk.yml
  tasks:
    - name: Create the partition
      community.general.parted:
        device: "{{ cardamom_disk }}"
        label: gpt
        number: 1
        name: cardamom
        part_start: 1MiB
        part_end: 1025MiB
        state: present

    - name: Create the file system
      community.general.filesystem:
        fstype: ext4
        dev: "{{ cardamom_part }}"

    - name: Read the UUID of the file system
      ansible.builtin.command:
        cmd: "blkid -s UUID -o value {{ cardamom_part }}"
      register: cardamom_uuid
      changed_when: false

    - name: Mount it by UUID now and at boot
      ansible.posix.mount:
        path: /mnt/cardamom
        src: "UUID={{ cardamom_uuid.stdout }}"
        fstype: ext4
        opts: defaults
        state: mounted
```

```bash
cd ~/rhce/auto-storage-03
cat vars/disk.yml
ansible-playbook --syntax-check partition.yml
ansible-playbook partition.yml
ansible partitioned -a "lsblk -f"
ansible partitioned -a "grep cardamom /etc/fstab"
```

Why it works: `parted` creates the partition table when the disk has none and then the partition; on a second run it finds partition 1 and changes nothing. `filesystem` formats only a device without a file system. A partition name such as `/dev/sdb1` can change when disks are added or the machine moves to another hypervisor, which is why `/etc/fstab` uses the UUID stored inside the file system. Ansible cannot know that UUID in advance, so a read-only `command` task fetches it; `changed_when: false` keeps that task from reporting a change on every run. `mount` with `state: mounted` creates the mount point, writes the `/etc/fstab` line and mounts the file system. The first megabyte stays free for the partition table and alignment, as `parted` and `fdisk` do by default.

Not verified on a real machine: the parameter names of `community.general.parted` in the collection version on `cp1` (check with `ansible-doc`); that a partition from `1MiB` to `1025MiB` comes out at 1 GiB (the check accepts 1014 to 1034 MiB); and that the first partition of the disk gets the name in `cardamom_part` (the disk name plus `1`, or plus `p1` when the disk name ends in a digit). The module needs the `parted` command on the node; `setup.sh` installs the package on `w1` if it is missing, and on another machine the playbook would start with an `ansible.builtin.dnf` task for it.
