---
id: za-17
title: Write a role with a template, a default and a handler
domain: roles
competency: role-roles
host: cp1
minutes: 15
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Roles
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_reuse_roles.html
  - label: Handlers
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_handlers.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01.

Create a role named `magpie` in the directory `roles` of the project directory. The role sets up an rsync daemon:

1. It installs the package `rsync-daemon`.
2. It creates the directory `/srv/magpie` with mode `0755`.
3. It writes `/etc/rsyncd.conf` from a template `rsyncd.conf.j2` that belongs to the role. The result has exactly this content, where `N` is the value of the role variable `magpie_max_connections` and `HOST` is the short host name from the facts:

   ```text
   # Managed by Ansible
   [magpie]
   path = /srv/magpie
   read only = yes
   max connections = N
   comment = magpie on HOST
   ```

4. The variable `magpie_max_connections` has the default value `4`, defined in the role so that a playbook can override it.
5. Whenever the template task changes the file, the service `rsyncd` is restarted through a handler of the role. It is not restarted when the file did not change.
6. The service `rsyncd` is running and starts at boot.

Then write the playbook `magpie.yml`. It applies the role to the hosts of `test`, and to no other host, with `magpie_max_connections` set to `6`, and contains no tasks itself. Run it.

## Hints

### Hint 1

`ansible-galaxy role init --init-path roles magpie` creates the skeleton: `tasks/main.yml`, `handlers/main.yml`, `defaults/main.yml`, `templates/` and more. Inside a role you leave out the `templates/` path: `src: rsyncd.conf.j2` is found on its own.

### Hint 2

A task gets `notify: <handler name>`; the handler with exactly that `name` lives in `handlers/main.yml` and runs once at the end of the play, and only if a notifying task reported "changed".

### Hint 3

In the playbook: `roles:` with an entry `role: magpie` and `vars:` under it. A value there beats the one in `defaults/main.yml`, because role defaults have the lowest precedence of all variables.

## Checks

- magpie.yml passes the syntax check
- roles/magpie has tasks, handlers and defaults with a main.yml each and the template rsyncd.conf.j2
- The role default of magpie_max_connections is 4
- The handler file of the role names the service rsyncd and a task notifies a handler
- magpie.yml applies the role and does not write rsyncd.conf itself
- rsync-daemon is installed and rsyncd is running and enabled on w1
- /srv/magpie is a directory with mode 0755 on w1
- /etc/rsyncd.conf on w1 has the module magpie with the path /srv/magpie and max connections = 6
- The comment line of the module holds the short host name of w1
- The running rsync daemon on w1 offers the module magpie and w2 has no rsync-daemon

## Solution

```bash
cd ~/rhce/exam-a
ansible-galaxy role init --init-path roles magpie
```

`roles/magpie/defaults/main.yml`:

```yaml
---
magpie_max_connections: 4
```

`roles/magpie/templates/rsyncd.conf.j2`:

```jinja
# Managed by Ansible
[magpie]
path = /srv/magpie
read only = yes
max connections = {{ magpie_max_connections }}
comment = magpie on {{ ansible_facts['hostname'] }}
```

`roles/magpie/tasks/main.yml`:

```yaml
---
- name: Install the rsync daemon
  ansible.builtin.dnf:
    name: rsync-daemon
    state: present

- name: Create the shared directory
  ansible.builtin.file:
    path: /srv/magpie
    state: directory
    mode: "0755"

- name: Write the daemon configuration
  ansible.builtin.template:
    src: rsyncd.conf.j2
    dest: /etc/rsyncd.conf
    owner: root
    group: root
    mode: "0644"
  notify: Restart rsyncd

- name: Start rsyncd now and at boot
  ansible.builtin.service:
    name: rsyncd
    state: started
    enabled: true
```

`roles/magpie/handlers/main.yml`:

```yaml
---
- name: Restart rsyncd
  ansible.builtin.service:
    name: rsyncd
    state: restarted
```

`magpie.yml`:

```yaml
---
- name: Rsync daemon through the magpie role
  hosts: test
  roles:
    - role: magpie
      vars:
        magpie_max_connections: 6
```

```bash
ansible-playbook --syntax-check magpie.yml
ansible-playbook magpie.yml
ansible-playbook magpie.yml      # second run: changed=0, the handler does not run
ansible test -a "rsync rsync://localhost/"
```

Why it works: a role is a fixed directory layout that Ansible reads by convention: tasks from `tasks/main.yml`, handlers from `handlers/main.yml`, lowest-priority variables from `defaults/main.yml`, and templates from `templates/`. The role sits in `roles` in the project directory, the first entry of `roles_path`, next to the role installed in za-09. The template task reports "changed" only when the rendered text differs from the file on the host, and only then does `notify` queue the handler, which runs once after all tasks. The value `6` in the playbook overrides the default `4` because role defaults lose against every other place a variable can come from. The last command asks the daemon for its module list and should print `magpie` with the comment.

Not verified on a real machine: that the package is called `rsync-daemon` and ships the unit `rsyncd.service` on the RHEL 10 family as it does on releases 8 and 9; that the daemon starts under SELinux with this configuration file; and that `rsync rsync://localhost/` lists the module from the host itself as the last check expects.
