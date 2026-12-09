---
id: za-10
title: Apply an installed role with variables
domain: roles
competency: role-roles
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Roles
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_reuse_roles.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01. This task uses the role `gannet` installed in za-09.

Write the playbook `finch.yml`. It applies the role `gannet` to the hosts of `webservers`, and to no other host, so that:

- the file `/etc/finch-note` exists with the single line `note=nesting`,
- its mode is `0600`,
- the file the role writes by default, `/etc/gannet-note`, is not created.

The playbook itself contains no tasks: the role does the work. Run the playbook.

## Hints

### Hint 1

A role you did not write documents itself in two places: `roles/gannet/defaults/main.yml` lists the variables with their default values, and `roles/gannet/tasks/main.yml` shows what is done with them.

### Hint 2

A play applies roles with the keyword `roles:`. An entry can be just the name, or a dictionary with `role:` and `vars:` to give the role its values.

### Hint 3

The role takes `gannet_file`, `gannet_text` and `gannet_mode`. Quote the mode: `gannet_mode: "0600"`.

## Checks

- finch.yml passes the syntax check
- finch.yml applies the role gannet and writes no file itself
- /etc/finch-note on w2 holds the single line note=nesting
- /etc/finch-note on w2 belongs to root and has mode 0600
- The note is on w2 only and no host has the default file /etc/gannet-note

## Solution

```bash
cd ~/rhce/exam-a
cat roles/gannet/defaults/main.yml roles/gannet/tasks/main.yml
```

`finch.yml`:

```yaml
---
- name: Note file through the gannet role
  hosts: webservers
  roles:
    - role: gannet
      vars:
        gannet_file: /etc/finch-note
        gannet_text: nesting
        gannet_mode: "0600"
```

```bash
ansible-playbook --syntax-check finch.yml
ansible-playbook finch.yml
ansible-playbook finch.yml      # second run: changed=0
ansible webservers -a "cat /etc/finch-note"
```

Why it works: `roles:` runs the tasks of each listed role before any `tasks:` of the play. Ansible finds `gannet` in `roles` next to the playbook, which is also the first entry of `roles_path` in `ansible.cfg`. The defaults of a role have the lowest precedence of all variables, so the three values under `vars:` replace them and the role writes `/etc/finch-note` instead of its default file. `webservers` has `prod` as its child, so the play reaches `w2` only. If the role is not installed, the syntax check already fails with "the role 'gannet' was not found": do za-09 first.
