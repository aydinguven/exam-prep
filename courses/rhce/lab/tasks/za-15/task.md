---
id: za-15
title: Logical volume with a fallback size, file system and mount
domain: automate
competency: auto-storage
host: cp1
minutes: 15
difficulty: 3
kind: build
snapshot: false
docs:
  - label: community.general.lvg module
    url: https://docs.ansible.com/ansible/latest/collections/community/general/lvg_module.html
  - label: community.general.lvol module
    url: https://docs.ansible.com/ansible/latest/collections/community/general/lvol_module.html
  - label: ansible.posix.mount module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/posix/mount_module.html
  - label: Blocks
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_blocks.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01. The directory holds the file `petrel-disk.yml`. It defines the variable `petrel_disk`: the empty disk to use on the host in `prod`. This is the only task of the exam that may use a disk, and it uses one on the hosts of `prod` only.

Write the playbook `petrel.yml`. It brings every host in `prod`, and no other host, to this state:

1. The volume group `vg_petrel` exists, with the whole disk named in `petrel_disk` as its only physical volume.
2. The logical volume `lv_petrel` in `vg_petrel` has a size of 12 GiB. Where the volume group is too small for that, the playbook prints the message `petrel: volume group too small, using 800 MiB`, creates the volume with 800 MiB instead and does not end in failure for the host.
3. `lv_petrel` holds an `xfs` file system.
4. The file system is mounted on `/mnt/petrel`, now and after a reboot.

The playbook reads the device from `petrel-disk.yml` and contains no disk device name of its own. Run it. It must end with `failed=0`.

## Hints

### Hint 1

Four modules, in the order of the numbered lines, none of them in `ansible.builtin`: `ansible-doc -l | grep -E 'lvg|lvol|filesystem|posix.mount'` shows where they live. `vars_files:` at play level loads the variable file.

### Hint 2

Asking for a volume that is larger than the free space in the volume group makes the task fail. A `block:` with the 12 GiB task and a `rescue:` with a `debug` message and the 800 MiB task turns that failure into the fallback. The other way is a `when:` on the size of the volume group, but the facts were gathered before the group existed.

### Hint 3

`community.general.lvol` takes `vg`, `lv` and `size` (`12g`, `800m`); `community.general.filesystem` takes `fstype` and `dev`, here `/dev/vg_petrel/lv_petrel`; `ansible.posix.mount` with `state: mounted` creates the mount point, writes `/etc/fstab` and mounts.

## Checks

- petrel.yml passes the syntax check
- petrel.yml uses the variable petrel_disk and names no disk itself
- petrel.yml asks for 12 GiB and carries the fallback message
- The volume group vg_petrel on w2 has the disk from petrel-disk.yml as its physical volume
- The logical volume lv_petrel in vg_petrel is 800 MiB in size
- lv_petrel holds an xfs file system that is mounted on /mnt/petrel
- /etc/fstab on w2 has an xfs entry for /mnt/petrel
- w2 has the volume group vg_petrel and neither cp1 nor w1 has it

## Solution

`petrel.yml`:

```yaml
---
- name: Petrel storage
  hosts: prod
  vars_files:
    - petrel-disk.yml
  tasks:
    - name: Create the volume group on the disk
      community.general.lvg:
        vg: vg_petrel
        pvs: "{{ petrel_disk }}"
        state: present

    - name: Logical volume with a fallback size
      block:
        - name: Create the logical volume with 12 GiB
          community.general.lvol:
            vg: vg_petrel
            lv: lv_petrel
            size: 12g
            state: present
      rescue:
        - name: Say that the volume group is too small
          ansible.builtin.debug:
            msg: "petrel: volume group too small, using 800 MiB"

        - name: Create the logical volume with 800 MiB
          community.general.lvol:
            vg: vg_petrel
            lv: lv_petrel
            size: 800m
            state: present

    - name: Create the file system
      community.general.filesystem:
        fstype: xfs
        dev: /dev/vg_petrel/lv_petrel

    - name: Mount it now and at boot
      ansible.posix.mount:
        path: /mnt/petrel
        src: /dev/vg_petrel/lv_petrel
        fstype: xfs
        state: mounted
```

```bash
cd ~/rhce/exam-a
cat petrel-disk.yml
ansible-playbook --syntax-check petrel.yml
ansible-playbook petrel.yml
ansible-playbook petrel.yml      # second run: changed=0, rescued=1
ansible prod -a "lvs vg_petrel"
ansible prod -a "findmnt /mnt/petrel"
```

Why it works: the tasks are the RHCSA steps (`vgcreate`, `lvcreate`, `mkfs`, mount plus `/etc/fstab`), each as a module that first looks at what exists. `lvg` turns the disk into a physical volume on its own. The disk has 10 GB, so `lvcreate` for 12 GiB fails; inside a `block` that failure hands control to `rescue`, which prints the message and creates the volume with 800 MiB, and the host counts as rescued, not failed. On a host with a larger disk the same playbook would create the 12 GiB volume and never enter `rescue`. On the second run the 12 GiB task fails again (the volume cannot grow that far) and the rescue task finds 800 MiB already in place. `filesystem` does not format a device that already carries the file system, and `mount` with `state: mounted` makes the result survive a reboot. The red "fatal" line in the output is expected; the recap line is what counts.

Not verified on a real machine: that `community.general.lvol` fails cleanly, without changing anything, both when it creates a volume larger than the volume group and when it is asked on the second run to grow the 800 MiB volume to 12 GiB; that `size: 800m` gives exactly 800 MiB as the check expects; and that the setup script finds the first empty disk of `w2` with its `lsblk` test on every hypervisor.
