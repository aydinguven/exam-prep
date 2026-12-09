---
id: auto-storage
title: Storage devices, file systems, file content and archiving
domain: automate
competency: auto-storage
order: 2
minutes: 30
---

## The idea

Storage on RHEL is built in layers, and each layer has a command you know from RHCSA and a module that replaces it:

| Layer | Command | Module |
|---|---|---|
| Partition | `parted` | `community.general.parted` |
| Volume group (creates the physical volume too) | `vgcreate` | `community.general.lvg` |
| Logical volume | `lvcreate`, `lvextend` | `community.general.lvol` |
| File system or swap signature | `mkfs.xfs`, `mkswap` | `community.general.filesystem` |
| `/etc/fstab` entry and mount | `mount` | `ansible.posix.mount` |

A storage playbook is these modules in that order. The second half of this lesson is about what is inside files (single lines, blocks, whole files) and about archives.

Two rules apply to every storage task:

1. **Never write a device name such as `/dev/sdb` from memory.** Names differ between machines. Take the device from a variable the task gives you, or from facts.
2. **Check the parameters with `ansible-doc`.** These modules come from `community.general`, and their options can change between collection versions.

## Look at the disks through facts

```bash
ansible storage -m ansible.builtin.setup -a "filter=ansible_devices"
ansible storage -m ansible.builtin.setup -a "filter=ansible_mounts"
ansible storage -b -m ansible.builtin.setup -a "filter=ansible_lvm"
ansible storage -a "lsblk"
```

In a playbook these are `ansible_facts['devices']` (a dictionary keyed by `sda`, `vdb`, ...), `ansible_facts['mounts']` (a list) and `ansible_facts['lvm']` (volume groups and logical volumes with their sizes). The `lvm` fact is only collected when facts are gathered as root and the LVM tools are installed. Facts are collected at the start of the play: after creating a volume group, run `ansible.builtin.setup` as a task if a later condition needs the new values.

## Partition, volume group, logical volume, file system, mount

```yaml
---
- name: Storage from a spare disk
  hosts: storage
  vars:
    data_disk: /dev/vdb
  tasks:
    - name: Create one partition of 2 GiB for LVM
      community.general.parted:
        device: "{{ data_disk }}"
        label: gpt
        number: 1
        part_end: 2GiB
        flags: [lvm]
        state: present

    - name: Create the volume group
      community.general.lvg:
        vg: vg_data
        pvs: "{{ data_disk }}1"
        state: present

    - name: Create the logical volume
      community.general.lvol:
        vg: vg_data
        lv: lv_reports
        size: 800m
        state: present

    - name: Create the file system
      community.general.filesystem:
        fstype: xfs
        dev: /dev/vg_data/lv_reports

    - name: Mount it now and at boot
      ansible.posix.mount:
        path: /srv/reports
        src: /dev/vg_data/lv_reports
        fstype: xfs
        opts: defaults
        state: mounted
```

The value of `data_disk` here is only an example; in a real task it comes from a variable file or a fact. A partition of an NVMe disk is named with a `p` (`/dev/nvme0n1p1`), so `"{{ data_disk }}1"` is right for `sd` and `vd` disks only. A whole disk can also be given to `lvg` directly, without a partition.

Why it works: every module looks first. `lvg` creates the physical volume and the group only if missing. `lvol` creates the volume, or grows it if `size` is larger than what exists. `filesystem` formats only a device without a file system, so data survives a second run. `mount` with `state: mounted` creates the mount point, writes `/etc/fstab` and mounts.

| `ansible.posix.mount` state | fstab | Mounted now |
|---|---|---|
| `mounted` | written | yes |
| `present` | written | unchanged |
| `unmounted` | unchanged | no |
| `absent` | removed | no, and the mount point is removed |

For `size`, a plain number or `800m` is absolute, `100%FREE` takes the rest of the group. To grow a volume and its file system together, `lvol` has `resizefs: true`. Swap space is formatted with `fstype: swap`; how to write its fstab entry is shown in the examples of `ansible-doc ansible.posix.mount`.

## Decide by what is there

A common task: "create a 1500 MiB volume; if the group is too small, print a message and create 800 MiB instead".

```yaml
---
- name: Size depends on free space
  hosts: storage
  tasks:
    - name: Stop politely when the volume group is missing
      ansible.builtin.debug:
        msg: Volume group vg_data does not exist
      when: ansible_facts['lvm']['vgs']['vg_data'] is not defined

    - name: Create the volume, with a smaller fallback
      when: ansible_facts['lvm']['vgs']['vg_data'] is defined
      block:
        - name: Try the full size
          community.general.lvol:
            vg: vg_data
            lv: lv_archive
            size: 1500m
      rescue:
        - name: Say so
          ansible.builtin.debug:
            msg: Could not create 1500 MiB, using 800 MiB

        - name: Create the smaller volume
          community.general.lvol:
            vg: vg_data
            lv: lv_archive
            size: 800m
```

## File content

| Module | Changes |
|---|---|
| `ansible.builtin.copy` with `content` | the whole file |
| `ansible.builtin.lineinfile` | one line: replace the match of `regexp`, or add `line` |
| `ansible.builtin.blockinfile` | several lines between two marker comments |
| `ansible.builtin.replace` | every match of a regular expression |
| `ansible.builtin.file` | owner, mode, links, `state: absent` |
| `ansible.builtin.stat` | nothing: reports whether a path exists and what it is |

```yaml
---
- name: File content
  hosts: all
  tasks:
    - name: Set one option
      ansible.builtin.lineinfile:
        path: /etc/chrony.conf
        regexp: "^#?logdir "
        line: logdir /var/log/chrony
        backup: true

    - name: Maintain a block of lines
      ansible.builtin.blockinfile:
        path: /etc/motd
        create: true
        mode: "0644"
        marker: "# {mark} ANSIBLE MANAGED BLOCK lab"
        block: |
          Managed host.
          Changes are overwritten.
```

`blockinfile` finds its own block by the marker lines, so a second run replaces the block instead of adding another. Two blocks in one file need two different markers. A result registered from `ansible.builtin.stat` answers "is the file there" with `<name>.stat.exists`.

## Archiving

```yaml
---
- name: Archives
  hosts: all
  tasks:
    - name: Pack a directory on the managed node
      community.general.archive:
        path: /etc/chrony.d
        dest: /root/chrony-backup.tar.gz
        format: gz
        mode: "0600"

    - name: Unpack an archive that is already on the managed node
      ansible.builtin.unarchive:
        src: /root/chrony-backup.tar.gz
        dest: /srv/restore
        remote_src: true

    - name: Copy an archive from the control node and unpack it
      ansible.builtin.unarchive:
        src: files/site.tar.gz
        dest: /var/www/html
```

`archive` works on the managed node. `format` accepts `gz`, `bz2`, `xz`, `zip` and `tar`. `unarchive` copies the archive from the control node first unless `remote_src: true` is set, and its `dest` directory must already exist.

## Exam traps

- `/dev/sdb` in a playbook is a guess. Use the variable or the fact.
- `ansible.builtin.mount` does not exist; the module is `ansible.posix.mount`. The LVM modules are in `community.general`.
- `state: present` on `mount` writes fstab but mounts nothing. The task usually wants `mounted`.
- `filesystem` with `force: true` reformats and destroys data. Leave it out.
- `lvol` refuses to shrink a volume unless forced. Do not force it on a volume with data.
- A missing mount point is created by `mount`, but a missing `dest` is not created by `unarchive`.
- The `lvm` fact is absent when facts were gathered without root.
- `lineinfile` with a `regexp` that matches nothing adds the line at the end, which may be the wrong section of the file. Use `insertafter` then.

## Find it on the system

- `ansible-doc community.general.parted`, `community.general.lvg`, `community.general.lvol`, `community.general.filesystem`
- `ansible-doc ansible.posix.mount`
- `ansible-doc ansible.builtin.lineinfile`, `ansible.builtin.blockinfile`, `ansible.builtin.replace`, `ansible.builtin.stat`
- `ansible-doc community.general.archive`, `ansible.builtin.unarchive`
- `less /usr/share/ansible/roles/rhel-system-roles.storage/README.md` for the storage system role, an alternative that describes pools and volumes in one variable

## Try it

On `cp1`, as `student`. Read-only: no disk is touched.

```bash
ansible -i w1,w2 all -a "lsblk -dn -o NAME,TYPE,SIZE"
ansible -i w1, all -m ansible.builtin.setup -a "filter=ansible_devices" | grep -E '"(sd|vd|nvme)[a-z0-9]*": \{'
ansible -i w1, all -m ansible.builtin.setup -a "filter=ansible_mounts" | grep -E '"(mount|fstype|device)"'
ansible -i w1, all -b -m ansible.builtin.setup -a "filter=ansible_lvm"
ansible -i w1,w2 all -m ansible.builtin.stat -a "path=/etc/fstab" | grep -E '"(exists|mode|pw_name)"'
ansible-doc community.general.lvol | sed -n '/EXAMPLES/,$p' | head -n 40
ansible-doc -s ansible.posix.mount
```

Then do the tasks for this topic.
