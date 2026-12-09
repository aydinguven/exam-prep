---
id: auto-storage-04
title: Logical volume with a fallback size and a missing volume group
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
  - label: Blocks (block, rescue, always)
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_blocks.html
---

## Task

Work on `cp1` in `/home/student/rhce/auto-storage-04`. The folder holds an `ansible.cfg` and an `inventory` with three hosts. Some of them have a volume group `vg_paprika`, and where it exists its size differs from host to host.

Create the playbook `lvm.yml`. It runs on all hosts and gives this result:

1. On a host with the volume group `vg_paprika`: a logical volume `lv_paprika` of 1000 MiB exists in it.
2. If the volume group is too small for that, the playbook prints the message `Could not create 1000 MiB, using 400 MiB` and creates `lv_paprika` with 400 MiB instead.
3. The logical volume holds an `xfs` file system. It is not mounted.
4. On a host without the volume group, the playbook prints the message `Volume group vg_paprika does not exist` and does nothing else there.

The playbook decides from what it finds on each host: it contains no host name, and the run ends with `failed=0` for every host.

## Hints

### Hint 1

`ansible all -m ansible.builtin.setup -a "filter=ansible_lvm"` shows what the facts know about LVM on each host: the dictionaries `vgs`, `lvs` and `pvs`. A volume group that exists is a key of `ansible_facts['lvm']['vgs']`.

### Hint 2

Two conditions on that key split the hosts: `when: "'vg_paprika' not in ansible_facts['lvm']['vgs']"` on an `ansible.builtin.debug` task, and the opposite on everything that works with the volume group. A `block:` lets you write the condition once for several tasks.

### Hint 3

For the size, try and fall back: put the `community.general.lvol` task with `size: 1000m` in a `block:` and add a `rescue:` section. The tasks under `rescue` run only if a task in the block failed, and the host then counts as rescued, not failed. In the rescue: the message, then `lvol` again with `size: 400m`.

## Checks

- lvm.yml passes the syntax check
- lvm.yml holds both messages word for word
- lvm.yml uses the LVM facts and names no host
- lv_paprika on w1 is 1000 MiB in size
- lv_paprika on w2 is 400 MiB in size
- lv_paprika holds an xfs file system and is not mounted on both nodes
- cp1 has no volume group vg_paprika

## Solution

```bash
cd ~/rhce/auto-storage-04
ansible all -m ansible.builtin.setup -a "filter=ansible_lvm"
```

`lvm.yml`:

```yaml
---
- name: Logical volume with a fallback size
  hosts: all
  tasks:
    - name: Report a missing volume group
      ansible.builtin.debug:
        msg: Volume group vg_paprika does not exist
      when: "'vg_paprika' not in (ansible_facts['lvm']['vgs'] | default({}))"

    - name: Work in the volume group where it exists
      when: "'vg_paprika' in (ansible_facts['lvm']['vgs'] | default({}))"
      block:
        - name: Create the logical volume, large if possible
          block:
            - name: Create lv_paprika with 1000 MiB
              community.general.lvol:
                vg: vg_paprika
                lv: lv_paprika
                size: 1000m
          rescue:
            - name: Say that the large size did not fit
              ansible.builtin.debug:
                msg: Could not create 1000 MiB, using 400 MiB

            - name: Create lv_paprika with 400 MiB
              community.general.lvol:
                vg: vg_paprika
                lv: lv_paprika
                size: 400m

        - name: Create the file system
          community.general.filesystem:
            fstype: xfs
            dev: /dev/vg_paprika/lv_paprika
```

```bash
ansible-playbook --syntax-check lvm.yml
ansible-playbook lvm.yml
ansible stores -a "lvs vg_paprika"
```

Why it works: fact gathering runs as root here (`become = True`), and for root the `setup` module lists the volume groups under `ansible_facts['lvm']['vgs']`. The two `when` conditions are opposites, so every host takes exactly one path: the host without the volume group only prints its message and is never asked to create anything, which is why it does not fail. Where the group exists, `lvol` tries 1000 MiB. On the host with the small group `lvcreate` reports that there is not enough free space, the task fails, and Ansible jumps to `rescue`: the message is printed and the volume is made with 400 MiB. A rescued failure shows up as `rescued=1` in the recap, with `failed=0`. A `when` on a block is applied to each task in it, including the nested block and its rescue. The file system task comes after the inner block, so it runs for both sizes. On a second run the small host goes through the rescue again (1000 MiB still does not fit) and finds the 400 MiB volume in place.

The fallback can also be decided in advance from the facts, for example with `ansible_facts['lvm']['vgs']['vg_paprika']['free_g']`, but that value changes once the volume exists; `block` and `rescue` ask the one question that matters: did it work?

Not verified on a real machine: that `ansible_facts['lvm']` is a dictionary with `vgs` on a host that has `lvm2` but no volume group (the `default({})` covers a missing key); that `community.general.lvol` fails cleanly, without creating anything, when 1000 MiB does not fit; and the sizes of the volume groups that `setup.sh` creates with `sfdisk`, `pvcreate` and `vgcreate` (about 1536 MiB on one node and 600 MiB on the other).
