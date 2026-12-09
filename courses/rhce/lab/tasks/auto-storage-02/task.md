---
id: auto-storage-02
title: Edit a configuration file in place, archive it and fetch the archive
domain: automate
competency: auto-storage
host: cp1
minutes: 20
difficulty: 2
kind: build
snapshot: false
docs:
  - label: ansible.builtin.blockinfile module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/blockinfile_module.html
  - label: community.general.archive module
    url: https://docs.ansible.com/ansible/latest/collections/community/general/archive_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/auto-storage-02`. The folder holds an `ansible.cfg` and an `inventory` with the group `presses` (both managed nodes). Every node has a configuration file `/etc/manganese/manganese.conf`. Look at it before you start.

Write a playbook `files.yml` for all hosts that changes the file in place, without replacing it as a whole:

1. The line that starts with `mode=` reads `mode=production`.
2. Every occurrence of the word `debug` in the file is replaced by `info`.
3. A block with the two lines `max_clients=50` and `timeout=30` stands at the end of the file, between the marker lines `# BEGIN ANSIBLE MANAGED BLOCK` and `# END ANSIBLE MANAGED BLOCK`.
4. All other lines stay as they are.

After these changes the playbook:

5. packs the directory `/etc/manganese` into the gzip-compressed tar archive `/var/tmp/manganese-conf.tar.gz` on the node,
6. copies that archive to the control node as `fetched/<name of the host in the inventory>.tar.gz` inside the project folder, for example `fetched/w1.tar.gz`.

Run the playbook.

## Hints

### Hint 1

Three modules edit text files, each for one job: `ansible.builtin.lineinfile` makes sure one line is there (or replaces the line a `regexp` matches), `ansible.builtin.replace` changes every match of a pattern, `ansible.builtin.blockinfile` manages several lines between two marker lines.

### Hint 2

The marker lines in the task are the defaults of `blockinfile`, so `path` and `block` are all it needs. Write the block with `block: |` and the two lines indented under it.

### Hint 3

`community.general.archive` packs files on the managed node (`path`, `dest`, `format: gz`). `ansible.builtin.fetch` copies from the node to the control node, the opposite direction of `copy`; with `flat: true` the `dest` is used as the file name exactly as you write it.

## Checks

- files.yml passes the syntax check
- manganese.conf on both nodes has mode=production as its only mode line
- No debug is left in the file and both level lines read info on both nodes
- max_clients=50 and timeout=30 stand between the default block markers on both nodes
- The lines listen=127.0.0.1 and the first comment line are still there on both nodes
- /var/tmp/manganese-conf.tar.gz on both nodes is a gzip tar archive that contains manganese.conf
- fetched/w1.tar.gz and fetched/w2.tar.gz on cp1 hold the edited manganese.conf

## Solution

```bash
cd ~/rhce/auto-storage-02
ansible all -a "cat /etc/manganese/manganese.conf"
```

`files.yml`:

```yaml
---
- name: Edit, archive and fetch the manganese configuration
  hosts: all
  tasks:
    - name: Set the mode
      ansible.builtin.lineinfile:
        path: /etc/manganese/manganese.conf
        regexp: '^mode='
        line: mode=production

    - name: Lower every log level
      ansible.builtin.replace:
        path: /etc/manganese/manganese.conf
        regexp: 'debug'
        replace: info

    - name: Add the limits block
      ansible.builtin.blockinfile:
        path: /etc/manganese/manganese.conf
        block: |
          max_clients=50
          timeout=30

    - name: Pack the configuration directory
      community.general.archive:
        path: /etc/manganese
        dest: /var/tmp/manganese-conf.tar.gz
        format: gz
        mode: "0600"

    - name: Bring the archive to the control node
      ansible.builtin.fetch:
        src: /var/tmp/manganese-conf.tar.gz
        dest: "fetched/{{ inventory_hostname }}.tar.gz"
        flat: true
```

```bash
ansible-playbook --syntax-check files.yml
ansible-playbook files.yml
tar -tzf fetched/w1.tar.gz
```

Why it works: the three editing modules read the file on the node, change only what their pattern describes and write it back, so lines you did not mention survive. `lineinfile` with `regexp` replaces the matching line; `replace` works on every match in the whole file; `blockinfile` appends its block at the end and wraps it in marker comments, which is how it finds and updates the block on the next run instead of adding a second one. The tasks run in order, so the archive already contains the edited file. `fetch` writes on the control node, relative to the playbook's folder, and `{{ inventory_hostname }}` gives every host its own file name; without `flat: true` it would build a directory tree `fetched/w1/var/tmp/...` instead.

Not verified on a real machine: that a relative `dest` of `ansible.builtin.fetch` is resolved against the playbook folder when `ansible-playbook` is started there (start the playbook from the project folder, as shown), and the member paths inside the archive made by `community.general.archive` (the checks only look at the file name `manganese.conf`).
