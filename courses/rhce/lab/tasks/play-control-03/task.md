---
id: play-control-03
title: Repair a playbook that does not run
domain: plays
competency: play-control
host: cp1
minutes: 10
difficulty: 3
kind: troubleshoot
snapshot: false
docs:
  - label: YAML syntax
    url: https://docs.ansible.com/ansible/latest/reference_appendices/YAMLSyntax.html
  - label: Using variables
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_variables.html
---

## Task

Work on `cp1` in `/home/student/rhce/play-control-03`. The folder holds an `ansible.cfg`, an `inventory` with the group `kilns` (both managed nodes) and a playbook `fix.yml` that a colleague left unfinished. It does not run.

The playbook is meant to do this on every host:

1. Create the directory `/etc/barium` with mode `0755`.
2. Write the file `/etc/barium/settings.conf` with the single line `mode=<value of the play variable barium_mode>`, which is `mode=active`.

Find and fix what is wrong in `fix.yml`, then run it. There are two faults. Keep the structure of the playbook: the value must still come from the variable `barium_mode`, not be typed into the task.

## Hints

### Hint 1

Start with `ansible-playbook --syntax-check fix.yml`. The message names a line and a column; the mistake is on that line or just above it.

### Hint 2

In YAML all keys of one mapping start in the same column. Compare the parameters of the first module with each other.

### Hint 3

A playbook can pass the syntax check and still fail when it runs: variables are only looked up at run time. Read the error of the second task carefully and compare the name it complains about with the name under `vars:`.

## Checks

- fix.yml passes the syntax check
- fix.yml still sets barium_mode to active and uses the variable for the file content
- /etc/barium is a directory with mode 0755 on both nodes
- /etc/barium/settings.conf on both nodes holds the line mode=active

## Solution

The two faults:

1. In the first task, `state: directory` is indented one space further than `path` and `mode`. YAML then no longer sees three keys of one mapping and stops with a syntax error.
2. In the second task, the expression reads `barium_mod`. The play defines `barium_mode`, so the task fails at run time with "'barium_mod' is undefined".

The repaired `fix.yml`:

```yaml
---
- name: Barium settings
  hosts: all
  vars:
    barium_mode: active
  tasks:
    - name: Create the settings directory
      ansible.builtin.file:
        path: /etc/barium
        state: directory
        mode: "0755"

    - name: Write the settings file
      ansible.builtin.copy:
        content: "mode={{ barium_mode }}\n"
        dest: /etc/barium/settings.conf
        mode: "0644"
```

```bash
cd ~/rhce/play-control-03
ansible-playbook --syntax-check fix.yml
ansible-playbook fix.yml
```

Why it works: Ansible reads a playbook in two stages. First the YAML parser turns the text into lists and mappings; indentation is the only thing that tells it what belongs together, so one extra space is fatal and nothing runs at all. `--syntax-check` catches this stage. Jinja2 expressions in `{{ }}` are evaluated later, per host, when the task runs, so a misspelled variable name passes the syntax check and fails on the first host that reaches the task. Fix the first error, run again, read the next error: that loop is the whole method.
