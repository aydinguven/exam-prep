---
id: za-01
title: Configuration file and inventory for the whole exam
domain: configure
competency: cfg-ansible
host: cp1
minutes: 15
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Ansible configuration settings
    url: https://docs.ansible.com/ansible/latest/reference_appendices/config.html
  - label: How to build your inventory
    url: https://docs.ansible.com/ansible/latest/inventory_guide/intro_inventory.html
---

## Task

Work on `cp1` in `/home/student/rhce/exam-a`. This is the project directory of the whole exam: every other task is solved in it and depends on the two files you create here. Do this task first.

1. Create `ansible.cfg` in the project directory so that every Ansible command started there:
   - uses the file `inventory` in the project directory,
   - connects as the user `student`,
   - becomes `root` on the managed host without being asked on the command line,
   - looks for roles in `roles` in the project directory first and in `/usr/share/ansible/roles` second,
   - looks for collections in `collections` in the project directory first and in `/usr/share/ansible/collections` second,
   - does not ask to confirm SSH host keys.
2. Create the static inventory file `inventory`:
   - group `dev` holds `cp1`, which Ansible reaches with the local connection instead of SSH,
   - group `test` holds `w1`,
   - group `prod` holds `w2`,
   - group `balancers` holds `cp1`,
   - group `webservers` has the group `prod` as its child,
   - every host in `webservers` has the variable `heron_site` with the value `exam`.
3. `ansible all -a id` must then report `uid=0(root)` from all three hosts.

## Hints

### Hint 1

`ansible-config init --disabled | less` prints every setting with its section and an explanation. `ansible --version` shows which configuration file is in use; `ansible-config dump --only-changed` shows what your file changed.

### Hint 2

In an INI inventory a group of groups is `[webservers:children]`, group variables go under `[webservers:vars]`, and a host variable such as `ansible_connection=local` is written after the host name on the same line. `ansible-inventory --graph --vars` shows the result.

### Hint 3

`ansible.cfg` needs `[defaults]` with `inventory`, `remote_user`, `roles_path`, `collections_path` and `host_key_checking`, and `[privilege_escalation]` with `become = True`. Several directories in one path setting are separated by a colon.

## Checks

- ansible.cfg in the project directory is the configuration file in use
- The inventory setting points at the file inventory in the project directory
- remote_user is student and privilege escalation is on by default
- Roles are searched in roles in the project directory and then in /usr/share/ansible/roles
- Collections are searched in collections in the project directory and then in /usr/share/ansible/collections
- The group dev holds only cp1, test holds only w1 and prod holds only w2
- The group balancers holds only cp1
- The group webservers has the child group prod and holds only w2
- cp1 is reached with the local connection
- w2 has the variable heron_site with the value exam and neither w1 nor cp1 has it
- An ad hoc id command runs as root on all three hosts

## Solution

`ansible.cfg`:

```ini
[defaults]
inventory = ./inventory
remote_user = student
roles_path = ./roles:/usr/share/ansible/roles
collections_path = ./collections:/usr/share/ansible/collections
host_key_checking = False

[privilege_escalation]
become = True
become_method = sudo
become_user = root
become_ask_pass = False
```

`inventory`:

```ini
[dev]
cp1 ansible_connection=local

[test]
w1

[prod]
w2

[balancers]
cp1

[webservers:children]
prod

[webservers:vars]
heron_site=exam
```

```bash
cd ~/rhce/exam-a
ansible --version | grep 'config file'
ansible-config dump --only-changed
ansible-inventory --graph --vars
ansible all -a id
```

Why it works: Ansible reads one configuration file, and `ansible.cfg` in the current directory wins over `~/.ansible.cfg` and `/etc/ansible/ansible.cfg` (only the variable `ANSIBLE_CONFIG` ranks higher). That is why every later task has to be started from this directory. Setting `roles_path` or `collections_path` replaces the built-in list, so the system directories must be named again: without `/usr/share/ansible/roles` the system roles are gone, and without `/usr/share/ansible/collections` so are `ansible.posix` and `community.general`. The project directory stands first because `ansible-galaxy` installs into the first entry. In the inventory, `:children` builds a group out of groups and `:vars` gives a variable to all its members, so `heron_site` reaches `w2` only. A variable on a host line belongs to the host in every group it is in; `ansible_connection=local` makes Ansible run modules for `cp1` directly instead of opening an SSH connection to itself.

Not verified on a real machine: that `ansible-config dump --only-changed` in ansible-core 2.16 names the two path settings `DEFAULT_ROLES_PATH` and `COLLECTIONS_PATHS` and prints relative entries as absolute paths, which is what the checks look for.
