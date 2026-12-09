---
id: core-concepts-02
title: Hardware report from facts, with a custom fact
domain: core
competency: core-concepts
host: cp1
minutes: 25
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Discovering variables, facts and magic variables
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_vars_facts.html
  - label: ansible.builtin.lineinfile module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/lineinfile_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/core-concepts-02`. The folder holds an `ansible.cfg`, an `inventory` with the group `gardens` (both managed nodes) and a `host_vars` directory that defines two disk names for every host, without `/dev/`: `fennel_disk_one` and `fennel_disk_two`. An empty report waits on `cp1`: `/opt/rhce/core-concepts-02/fennel-report.empty`. Look at it first.

Create the playbook `hwreport.yml`. On every host in `gardens` it:

1. Installs the empty report as `/root/fennel-report.txt`.
2. Replaces the placeholder values in that file:
   - `HOST`: the name of the host in the inventory
   - `MEMORY_MB`: the total memory in MB
   - `BIOS`: the BIOS version
   - `DISK_ONE_SIZE`: the size of the disk `fennel_disk_one`, as the facts give it (for example `10.00 GB`)
   - `DISK_TWO_SIZE`: the size of the disk `fennel_disk_two`, or `NONE` if the host has no such disk
3. Installs the custom fact file `/etc/ansible/facts.d/fennel.fact` with the section `garden` and in it the key `plot` with the value `bed-<name of the host in the inventory>`.
4. In a second play of the same playbook, sets `PLOT` in the report to the value of that custom fact, read from the facts.

The comment line of the report stays, and so does the order of the lines. Run the playbook.

## Hints

### Hint 1

`ansible w1 -m ansible.builtin.setup | less` shows every fact. Search for `memtotal_mb`, `bios_version` and `devices`: `devices` is a dictionary with one key per disk, and each disk has a `size`. In a playbook all of them are under `ansible_facts`, without the `ansible_` prefix.

### Hint 2

One `ansible.builtin.lineinfile` task with a loop fills in the lines: `regexp: "^{{ item.key }}="` finds the line and `line:` replaces it. For a disk that may be missing, test first whether its name is a key of `ansible_facts['devices']`: `{{ a if condition else b }}`.

### Hint 3

Facts are gathered once, at the start of a play. A fact file you install during a play is therefore not in `ansible_facts` yet. A second play gathers facts again, and the value is then at `ansible_facts['ansible_local']['fennel']['garden']['plot']`: file name, section, key.

## Checks

- hwreport.yml passes the syntax check
- hwreport.yml reads the custom fact through ansible_local and has two plays
- The report on both nodes keeps the comment line and names the host
- MEMORY_MB is the total memory of each node in MB
- BIOS is the BIOS version of each node
- DISK_ONE_SIZE is a size in GB and DISK_TWO_SIZE is NONE on both nodes
- /etc/ansible/facts.d/fennel.fact on both nodes has the section garden with the key plot
- PLOT in the report is the value of the custom fact on both nodes
- No placeholder is left and the report still has seven lines on both nodes

## Solution

```bash
cd ~/rhce/core-concepts-02
cat /opt/rhce/core-concepts-02/fennel-report.empty
cat host_vars/w1.yml
ansible w1 -m ansible.builtin.setup -a "filter=ansible_devices" | less
```

`hwreport.yml`:

```yaml
---
- name: Hardware report
  hosts: gardens
  tasks:
    - name: Install the empty report once
      ansible.builtin.copy:
        src: /opt/rhce/core-concepts-02/fennel-report.empty
        dest: /root/fennel-report.txt
        mode: "0644"
        force: false

    - name: Fill in the values from the facts
      ansible.builtin.lineinfile:
        path: /root/fennel-report.txt
        regexp: "^{{ item.key }}="
        line: "{{ item.key }}={{ item.value }}"
      loop:
        - key: HOST
          value: "{{ inventory_hostname }}"
        - key: MEMORY_MB
          value: "{{ ansible_facts['memtotal_mb'] }}"
        - key: BIOS
          value: "{{ ansible_facts['bios_version'] }}"
        - key: DISK_ONE_SIZE
          value: "{{ ansible_facts['devices'][fennel_disk_one]['size'] if fennel_disk_one in ansible_facts['devices'] else 'NONE' }}"
        - key: DISK_TWO_SIZE
          value: "{{ ansible_facts['devices'][fennel_disk_two]['size'] if fennel_disk_two in ansible_facts['devices'] else 'NONE' }}"

    - name: Create the directory for custom facts
      ansible.builtin.file:
        path: /etc/ansible/facts.d
        state: directory
        mode: "0755"

    - name: Install the custom fact
      ansible.builtin.copy:
        content: "[garden]\nplot=bed-{{ inventory_hostname }}\n"
        dest: /etc/ansible/facts.d/fennel.fact
        mode: "0644"

- name: Add the custom fact to the report
  hosts: gardens
  tasks:
    - name: Fill in the plot
      ansible.builtin.lineinfile:
        path: /root/fennel-report.txt
        regexp: "^PLOT="
        line: "PLOT={{ ansible_facts['ansible_local']['fennel']['garden']['plot'] }}"
```

```bash
ansible-playbook --syntax-check hwreport.yml
ansible-playbook hwreport.yml
ansible all -a "cat /root/fennel-report.txt"
ansible w1 -m ansible.builtin.setup -a "filter=ansible_local"
```

Why it works: every play starts with "Gathering Facts", which runs the `setup` module and fills `ansible_facts` for each host, so `memtotal_mb`, `bios_version` and `devices` describe the machine the task is running on. `lineinfile` with `regexp` replaces the one line that starts with the key and leaves the rest, which keeps the comment and the order. A disk that does not exist is simply not a key of `devices`; asking for it directly would stop the play with an "undefined variable" error, so the expression tests `in` first and writes `NONE` otherwise. `copy` with `force: false` only writes the report when it is missing, so a second run does not put the placeholders back. The `setup` module also reads every `*.fact` file under `/etc/ansible/facts.d` (INI or JSON), but only when it runs: the file installed in the first play shows up in the facts of the second play, under `ansible_local`, then the file name, the section and the key. Calling `ansible.builtin.setup` as a task after installing the file would refresh the facts inside one play as well.

Not verified on a real machine: that the fact `bios_version` equals the content of `/sys/class/dmi/id/bios_version` on the lab VMs (the check compares the two and expects `NA` when the file is missing), and that the size of a 10 GB disk is reported with the unit `GB`.
