---
id: za-03
title: Ad hoc command and a hardware report built from facts
domain: core
competency: core-concepts
host: cp1
minutes: 15
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Introduction to ad hoc commands
    url: https://docs.ansible.com/ansible/latest/command_guide/intro_adhoc.html
  - label: Discovering variables, facts and magic variables
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_vars_facts.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01.

1. With a single ad hoc command (no playbook), create the file `/etc/falcon-adhoc` on every host of the inventory. It contains the line `managed by falcon`, belongs to `root` and has mode `0640`. Save the command in the script `falcon-adhoc.sh` in the project directory and run the script.
2. Write the playbook `falcon.yml`. It creates `/etc/falcon-report.txt` on every host of the inventory with exactly these four lines, in this order, the values taken from the facts of the host:

   ```text
   HOST=<short host name>
   MEMORY_MB=<total memory in MiB>
   DISK_VDB=<size of the disk vdb as the facts give it>
   DISK_SDB=<size of the disk sdb as the facts give it>
   ```

   Where a host has no disk of that name, the value is `NONE`. The playbook must not fail on such a host.
3. Run the playbook.

## Hints

### Hint 1

An ad hoc command is `ansible <pattern> -m <module> -a "<arguments>"`. The module that writes a file with given content also sets owner and mode. To see the facts of a host: `ansible w1 -m ansible.builtin.setup | less`, or with a filter, `-a "filter=ansible_devices"`.

### Hint 2

Module arguments on the command line are `key=value` pairs; a value with spaces needs quotes inside the outer quotes: `-a "content='managed by falcon' dest=/etc/falcon-adhoc ..."`.

### Hint 3

The facts are `ansible_facts['hostname']`, `ansible_facts['memtotal_mb']` and `ansible_facts['devices']`, a dictionary with one key per disk; each disk has a `size`. Asking for a key that is not there is an error, so test first: `'vdb' in ansible_facts['devices']`.

## Checks

- falcon-adhoc.sh holds an ad hoc ansible command and does not call ansible-playbook or ansible-navigator
- /etc/falcon-adhoc on all three hosts holds the line managed by falcon
- /etc/falcon-adhoc on all three hosts belongs to root and has mode 0640
- falcon.yml passes the syntax check
- /etc/falcon-report.txt on all three hosts has exactly four lines
- The HOST line holds the short host name of each host
- The MEMORY_MB line holds the total memory of each host in MiB
- The DISK_VDB line holds a size where the host has a disk vdb and NONE where it has none
- The DISK_SDB line holds a size where the host has a disk sdb and NONE where it has none

## Solution

`falcon-adhoc.sh`:

```bash
#!/usr/bin/env bash
ansible all -m ansible.builtin.copy -a "content='managed by falcon' dest=/etc/falcon-adhoc owner=root group=root mode=0640"
```

```bash
cd ~/rhce/exam-a
bash falcon-adhoc.sh
```

`falcon.yml`:

```yaml
---
- name: Hardware report built from facts
  hosts: all
  tasks:
    - name: Write the report
      ansible.builtin.copy:
        content: |
          HOST={{ ansible_facts['hostname'] }}
          MEMORY_MB={{ ansible_facts['memtotal_mb'] }}
          DISK_VDB={{ ansible_facts['devices']['vdb']['size'] if 'vdb' in ansible_facts['devices'] else 'NONE' }}
          DISK_SDB={{ ansible_facts['devices']['sdb']['size'] if 'sdb' in ansible_facts['devices'] else 'NONE' }}
        dest: /etc/falcon-report.txt
        owner: root
        group: root
        mode: "0644"
```

```bash
ansible-playbook --syntax-check falcon.yml
ansible-playbook falcon.yml
ansible-playbook falcon.yml      # second run: changed=0
ansible all -a "cat /etc/falcon-report.txt"
```

Why it works: an ad hoc command runs one module on a host pattern without a playbook; `ansible.cfg` supplies the inventory, the remote user and `become`, so the file is written as `root`, on `cp1` through the local connection. A play gathers facts before its first task and stores them per host in `ansible_facts`, so the same task writes different values on every host. `ansible_facts['devices']` only has keys for disks that exist; the inline `if ... else` asks whether the key is there before using it, so a host without that disk gets `NONE` instead of an "undefined variable" failure. The block scalar `content: |` keeps the line breaks and ends the file with a newline. `ansible <host> -m ansible.builtin.setup` is how you find a fact name on the exam.

Not verified on a real machine: that `ansible_facts['memtotal_mb']` equals `MemTotal` from `/proc/meminfo` divided by 1024 and rounded down (the check computes it that way), and that the size string of a disk in the facts starts with a digit (for example `10.00 GB`), which is all the check asks of it.
