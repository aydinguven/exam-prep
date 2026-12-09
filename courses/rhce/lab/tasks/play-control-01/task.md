---
id: play-control-01
title: Loop over a list and act on a registered result
domain: plays
competency: play-control
host: cp1
minutes: 15
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Loops
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_loops.html
  - label: Conditionals
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_conditionals.html
---

## Task

Work on `cp1` in `/home/student/rhce/play-control-01`. The folder holds an `ansible.cfg`, an `inventory` with the group `furnaces` (both managed nodes) and a variable file `vars/magnesium.yml` that defines the list `magnesium_dirs`. Each node has a file `/etc/magnesium-tier` that contains one word, either `primary` or `standby`.

Write a playbook `control.yml` for all hosts that:

1. loads `vars/magnesium.yml` and creates one directory `/srv/magnesium/<name>` with mode `0750` for every name in `magnesium_dirs`. The names must not be written into the playbook: if someone adds a name to the list, the next run creates that directory too.
2. reads `/etc/magnesium-tier` on the node with a command and keeps the result. This task must never report "changed".
3. only on a node whose tier is `primary`, creates the file `/srv/magnesium/PRIMARY` with the line `this node is primary`. Decide this from the result of step 2, not from the host name.

Run the playbook.

## Hints

### Hint 1

A play loads a variable file with `vars_files:`. A task repeats once per list element with `loop:`; inside the task the current element is `{{ item }}`.

### Hint 2

`register: <name>` stores what a task returned. For a command the text it printed is in `<name>.stdout`. Run the play once with an `ansible.builtin.debug` task that prints the registered variable to see everything in it.

### Hint 3

`when:` takes a bare expression without curly braces: `when: tier.stdout == 'primary'`. A command always reports "changed" unless you add `changed_when: false`.

## Checks

- control.yml passes the syntax check
- control.yml takes the directory names from vars/magnesium.yml and does not spell them out
- The directories inbox, outbox and archive exist under /srv/magnesium with mode 0750 on both nodes
- /srv/magnesium/PRIMARY on w1 holds the line this node is primary
- w2 has the directories but no /srv/magnesium/PRIMARY

## Solution

`control.yml`:

```yaml
---
- name: Magnesium directories and tier marker
  hosts: all
  vars_files:
    - vars/magnesium.yml
  tasks:
    - name: Create one directory per list entry
      ansible.builtin.file:
        path: "/srv/magnesium/{{ item }}"
        state: directory
        mode: "0750"
      loop: "{{ magnesium_dirs }}"

    - name: Read the tier of this node
      ansible.builtin.command:
        cmd: cat /etc/magnesium-tier
      register: tier
      changed_when: false

    - name: Mark the primary node
      ansible.builtin.copy:
        content: "this node is primary\n"
        dest: /srv/magnesium/PRIMARY
        mode: "0644"
      when: tier.stdout == 'primary'
```

```bash
cd ~/rhce/play-control-01
ansible-playbook --syntax-check control.yml
ansible-playbook control.yml
```

Why it works: `loop` runs the task once for each element of the list and puts the element in `item`, so the playbook never names a directory itself. `register` saves the module's return value per host: `tier` on `w1` holds a different `stdout` than `tier` on `w2`. `when` is evaluated on each host separately, so the last task runs on the primary node and shows `skipping` on the other. `ansible.builtin.command` cannot know whether a command changed anything and says "changed" every time; `changed_when: false` tells Ansible that reading a file changes nothing.
