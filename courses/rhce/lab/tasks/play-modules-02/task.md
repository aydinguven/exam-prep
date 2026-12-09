---
id: play-modules-02
title: One playbook, seven common modules
domain: plays
competency: play-modules
host: cp1
minutes: 20
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Index of ansible.builtin modules
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/index.html
  - label: ansible.builtin.lineinfile module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/lineinfile_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/play-modules-02`. The folder holds an `ansible.cfg` and an `inventory` with the group `dbservers` (both managed nodes). Each node already has a file `/etc/iridium.conf`.

Write a playbook `iridium.yml` that brings every host in `dbservers` to this state:

1. The package `mariadb-server` is installed.
2. The service `mariadb` is running and starts at boot.
3. The group `iridium` exists.
4. The user `iridiumop` exists, has `iridium` as a supplementary group and `/sbin/nologin` as its shell.
5. The directory `/srv/iridium` exists with owner `iridiumop`, group `iridium` and mode `2770`.
6. The file `/srv/iridium/README` contains exactly the line `Managed by Ansible`, with group `iridium` and mode `0640`.
7. In `/etc/iridium.conf` the line that starts with `level=` reads `level=high`. There is only one such line and the rest of the file is unchanged.

Run the playbook. A second run must report no changes.

## Hints

### Hint 1

One task per numbered point, in an order that works: a group before the user that joins it, the user before the directory it owns. `ansible-doc -l ansible.builtin | less` lists the built-in modules; every `ansible-doc <module>` ends with examples.

### Hint 2

Directory: `ansible.builtin.file` with `state: directory`. Write a mode with a leading special bit as a quoted string, `"2770"`. Fixed file content: `ansible.builtin.copy` with `content:`.

### Hint 3

To change a line in place, `ansible.builtin.lineinfile` needs both `regexp: '^level='` (which line to replace) and `line: level=high` (what it becomes). Without `regexp` it would only append a second line. For the user: `groups: iridium` and `append: true`.

## Checks

- iridium.yml passes the syntax check
- mariadb-server is installed on both nodes
- mariadb is running and enabled on both nodes
- The user iridiumop is in the group iridium and has the shell /sbin/nologin on both nodes
- /srv/iridium is a directory with owner iridiumop, group iridium and mode 2770 on both nodes
- /srv/iridium/README holds the line Managed by Ansible with group iridium and mode 0640 on both nodes
- /etc/iridium.conf has level=high as its only level line and still has owner=nobody on both nodes

## Solution

`iridium.yml`:

```yaml
---
- name: Iridium database hosts
  hosts: dbservers
  tasks:
    - name: Install the database server
      ansible.builtin.dnf:
        name: mariadb-server
        state: present

    - name: Start the database now and at boot
      ansible.builtin.service:
        name: mariadb
        state: started
        enabled: true

    - name: Create the group
      ansible.builtin.group:
        name: iridium
        state: present

    - name: Create the user
      ansible.builtin.user:
        name: iridiumop
        groups: iridium
        append: true
        shell: /sbin/nologin
        state: present

    - name: Create the shared directory
      ansible.builtin.file:
        path: /srv/iridium
        state: directory
        owner: iridiumop
        group: iridium
        mode: "2770"

    - name: Write the README
      ansible.builtin.copy:
        content: "Managed by Ansible\n"
        dest: /srv/iridium/README
        owner: root
        group: iridium
        mode: "0640"

    - name: Raise the level
      ansible.builtin.lineinfile:
        path: /etc/iridium.conf
        regexp: '^level='
        line: level=high
```

```bash
cd ~/rhce/play-modules-02
ansible-playbook --syntax-check iridium.yml
ansible-playbook iridium.yml
ansible-playbook iridium.yml      # second run: changed=0
```

Why it works: each module compares the state you describe with what it finds and only acts on a difference, so the second run changes nothing. Tasks run from top to bottom on every host, which is why the group comes before the user and the user before the directory. `append: true` adds `iridium` to the user's supplementary groups instead of replacing the list. `lineinfile` with `regexp` replaces the last matching line with `line`; on the second run the line already reads `level=high` and the module reports `ok`. Modes are quoted so YAML keeps them as text: an unquoted `0640` would be read as a number.
