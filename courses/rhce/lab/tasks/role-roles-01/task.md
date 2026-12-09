---
id: role-roles-01
title: Create a role and use it in a playbook
domain: roles
competency: role-roles
host: cp1
minutes: 20
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Roles
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_reuse_roles.html
  - label: Handlers
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_handlers.html
---

## Task

Work on `cp1` in `/home/student/rhce/role-roles-01`. The folder holds an `ansible.cfg` and an `inventory` with the group `casting` (both managed nodes).

1. Create the skeleton of a role named `bismuth` in the directory `roles` of the project folder, with the tool Ansible provides for that.
2. Give the role this behaviour:
   - It has a default variable `bismuth_greeting` with the value `hello`.
   - It installs `/etc/bismuth.conf` (mode `0644`) from a template `bismuth.conf.j2` that belongs to the role. The file has two lines: `greeting=<value of bismuth_greeting>` and `host=<short host name of the node, from its facts>`.
   - It has a handler that writes the line `reloaded` into `/etc/bismuth.stamp`. The handler runs only when `/etc/bismuth.conf` was changed.
3. Write a playbook `bismuth.yml` that applies the role to all hosts with `bismuth_greeting` set to `welcome`. The playbook has no tasks of its own.
4. Run the playbook.

## Hints

### Hint 1

`ansible-galaxy role init --init-path roles bismuth` creates `roles/bismuth` with every standard directory. Each directory has one job: `tasks/main.yml` is the task list, `handlers/main.yml` the handlers, `defaults/main.yml` the variables a user may override, `templates/` the Jinja2 files.

### Hint 2

The files in a role contain bare lists or mappings, not plays: `tasks/main.yml` starts directly with `- name: ...`. Inside the role, `src: bismuth.conf.j2` finds the file in the role's own `templates` directory.

### Hint 3

A task triggers a handler with `notify: <handler name>`, and only when the task reports "changed". In the playbook, pass the variable where the role is listed: `roles:` then `- role: bismuth` with `vars:` under it.

## Checks

- bismuth.yml passes the syntax check
- roles/bismuth has tasks, handlers, defaults and meta with a main.yml each and the template bismuth.conf.j2
- The role default of bismuth_greeting is hello
- bismuth.yml applies the role and does not write /etc/bismuth.conf itself
- /etc/bismuth.conf on both nodes has greeting=welcome and a host line with the short host name
- The handler left /etc/bismuth.stamp with the line reloaded on both nodes

## Solution

```bash
cd ~/rhce/role-roles-01
ansible-galaxy role init --init-path roles bismuth
```

`roles/bismuth/defaults/main.yml`:

```yaml
---
bismuth_greeting: hello
```

`roles/bismuth/templates/bismuth.conf.j2`:

```jinja
greeting={{ bismuth_greeting }}
host={{ ansible_facts['hostname'] }}
```

`roles/bismuth/tasks/main.yml`:

```yaml
---
- name: Install the bismuth configuration
  ansible.builtin.template:
    src: bismuth.conf.j2
    dest: /etc/bismuth.conf
    owner: root
    group: root
    mode: "0644"
  notify: Record bismuth reload
```

`roles/bismuth/handlers/main.yml`:

```yaml
---
- name: Record bismuth reload
  ansible.builtin.copy:
    content: "reloaded\n"
    dest: /etc/bismuth.stamp
    mode: "0644"
```

`bismuth.yml`:

```yaml
---
- name: Apply the bismuth role
  hosts: all
  roles:
    - role: bismuth
      vars:
        bismuth_greeting: welcome
```

```bash
ansible-playbook --syntax-check bismuth.yml
ansible-playbook bismuth.yml
```

Why it works: a role is a directory layout that Ansible knows how to load. Listing `bismuth` under `roles:` makes the play look in `./roles` next to the playbook (then in the configured `roles_path`), run `tasks/main.yml`, and make the role's handlers, defaults and templates available. Values in `defaults/main.yml` have the lowest precedence of all variables, so `welcome` from the playbook replaces `hello`. The handler runs once at the end of the play, and only on hosts where the template task changed the file; on a second run nothing is notified. In a real role the handler would restart the service that reads the file.
