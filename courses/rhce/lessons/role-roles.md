---
id: role-roles
title: Create, install and use roles
domain: roles
competency: role-roles
order: 1
minutes: 25
---

## The idea

A **role** is a folder with a fixed layout that packages everything needed for one job: tasks, handlers, default variables, files and templates. A playbook then says "apply role `webserver` to these hosts" instead of repeating forty lines. Roles are how Ansible content is shared: you write your own, install other people's, and RHEL ships a set called the **system roles**.

Ansible loads the pieces by their location. A file named `tasks/main.yml` is the task list, `handlers/main.yml` holds the handlers, and so on. There is nothing to register.

```text
roles/
  webserver/
    defaults/main.yml     variables the user of the role may override
    vars/main.yml         variables that should not be overridden
    tasks/main.yml        the tasks
    handlers/main.yml     the handlers
    templates/            files for ansible.builtin.template
    files/                files for ansible.builtin.copy
    meta/main.yml         author, supported platforms, dependencies
    README.md             what the role does and which variables it takes
```

## Create a role

```bash
mkdir roles
ansible-galaxy role init --init-path roles webserver     # creates the whole skeleton
```

Delete the directories you do not use. Then fill in the files. They contain plain lists and dictionaries, with no `hosts:` and no `tasks:` key.

`roles/webserver/defaults/main.yml`:

```yaml
---
webserver_package: httpd
webserver_port: 80
webserver_message: Managed by the webserver role
```

`roles/webserver/tasks/main.yml`:

```yaml
---
- name: Install the web server
  ansible.builtin.dnf:
    name: "{{ webserver_package }}"
    state: present

- name: Set the port
  ansible.builtin.lineinfile:
    path: /etc/httpd/conf/httpd.conf
    regexp: "^Listen "
    line: "Listen {{ webserver_port }}"
  notify: Restart the web server

- name: Deploy the start page
  ansible.builtin.template:
    src: index.html.j2
    dest: /var/www/html/index.html
    mode: "0644"

- name: Start the web server now and at boot
  ansible.builtin.service:
    name: "{{ webserver_package }}"
    state: started
    enabled: true
```

`roles/webserver/handlers/main.yml`:

```yaml
---
- name: Restart the web server
  ansible.builtin.service:
    name: "{{ webserver_package }}"
    state: restarted
```

`roles/webserver/templates/index.html.j2`:

```jinja
{{ webserver_message }} on {{ ansible_facts['hostname'] }}
```

Inside a role, `src: index.html.j2` is found in the role's own `templates/` directory and a `copy` source in its `files/` directory, without a path. Prefix every variable with the role name (`webserver_`), so two roles never collide.

## Use a role in a playbook

```yaml
---
- name: Web servers through a role
  hosts: web
  pre_tasks:
    - name: Runs before the roles
      ansible.builtin.debug:
        msg: Starting
  roles:
    - role: webserver
      vars:
        webserver_port: 8080
  tasks:
    - name: Runs after the roles
      ansible.builtin.debug:
        msg: Roles are done
```

The order inside a play is fixed: `pre_tasks`, then `roles`, then `tasks`, then `post_tasks`, whatever order you write them in. Notified handlers run after `pre_tasks`, after `roles` and `tasks` together, and after `post_tasks`.

A role can also be called from the task list, which lets you place it between other tasks or under a condition:

```yaml
---
- name: Role called as a task
  hosts: web
  tasks:
    - name: Apply the role only on hosts with enough memory
      ansible.builtin.include_role:
        name: webserver
      vars:
        webserver_port: 8080
      when: ansible_facts['memtotal_mb'] >= 512
```

`ansible.builtin.import_role` does the same but is read in when the playbook is parsed; `include_role` is processed when the play reaches it.

Variables in `defaults/` have the lowest precedence of all, so a value from the play, the inventory or `-e` replaces them. Variables in the role's `vars/` are stronger than play and inventory variables.

Ansible looks for roles in a `roles/` directory next to the playbook, then in the `roles_path` from `ansible.cfg`. The default path is `~/.ansible/roles`, `/usr/share/ansible/roles` and `/etc/ansible/roles`.

## Install roles

Roles come from Ansible Galaxy, a Git repository, a URL or a tarball. A **requirements file** lists them so the installation can be repeated:

```yaml
---
- src: https://git.example.com/team/ansible-role-motd.git
  scm: git
  version: v1.2.0
  name: motd

- src: /opt/roles/antimony-1.0.0.tar.gz
  name: antimony
```

```bash
ansible-galaxy role install -r requirements.yml -p roles
ansible-galaxy role list -p roles
ansible-galaxy role remove -p roles motd
```

`src` says where the role comes from, `name` what its directory is called afterwards (and so the name you use in the playbook), `version` a tag, branch or commit. `-p roles` installs into the project. Without `-p` the role goes to the first directory of `roles_path`. If a plain path to a tarball is not accepted as `src`, try the form `file:///opt/roles/antimony-1.0.0.tar.gz`, and see `ansible-galaxy role install --help`.

After installing, read the role: `README.md`, `defaults/main.yml` and `tasks/main.yml` tell you which variables to set.

## RHEL system roles

The package `rhel-system-roles` puts ready-made roles into `/usr/share/ansible/roles`, named `rhel-system-roles.<name>`: `timesync`, `selinux`, `firewall`, `storage`, `network` and more. That directory is on the default role path, so they work without installing anything. Each role is driven only through its documented variables.

```yaml
---
- name: Time servers through the system role
  hosts: all
  vars:
    timesync_ntp_servers:
      - hostname: 0.pool.ntp.org
        iburst: true
  roles:
    - role: rhel-system-roles.timesync
```

The variable names come from the role's `README.md`. Check them there before you rely on this example: the layout can differ between versions of the package.

## Exam traps

- Files in a role are task lists, not plays. A `tasks/main.yml` that starts with `- hosts:` fails.
- `ansible-galaxy role init webserver` creates the role in the current directory. Run it inside `roles/` or add `--init-path roles`.
- `roles:` entries run before `tasks:`, even if `tasks:` is written first.
- A role installed without `-p` lands in `~/.ansible/roles`, not in the project the task names.
- The name in the playbook is the directory name of the role. Without `name:` in the requirements file, a role from a URL gets the name of the repository or tarball.
- Setting a role's variable under play `vars:` works, but so does a typo: an unknown variable name is silently ignored and the default stays.
- A role's handler is notified by its `name`, as anywhere else.

## Find it on the system

- `ansible-galaxy role --help`, `ansible-galaxy role init --help`, `ansible-galaxy role install --help`
- `ls /usr/share/ansible/roles` and `less /usr/share/ansible/roles/rhel-system-roles.timesync/README.md`
- `/usr/share/doc/rhel-system-roles/` holds example playbooks for each system role, if the package installed its documentation
- `ansible-doc ansible.builtin.include_role`, `ansible-doc ansible.builtin.import_role`
- `ansible-config dump | grep -i roles_path`

## Try it

On `cp1`, as `student`. The role only prints a message.

```bash
mkdir -p ~/try-roles/roles && cd ~/try-roles
ansible-galaxy role init --init-path roles tryrole
find roles/tryrole -type f
printf -- '---\ntryrole_text: default text\n' > roles/tryrole/defaults/main.yml
printf -- '---\n- name: Print the text\n  ansible.builtin.debug:\n    msg: "{{ tryrole_text }}"\n' > roles/tryrole/tasks/main.yml
cat > site.yml <<'EOF'
---
- name: Try a role
  hosts: all
  gather_facts: false
  roles:
    - role: tryrole
      vars:
        tryrole_text: text from the play
EOF
ansible-playbook -i w1,w2 site.yml
ansible-galaxy role list
ls /usr/share/ansible/roles
cd ~ && rm -rf ~/try-roles
```

Then do the tasks for this topic.
