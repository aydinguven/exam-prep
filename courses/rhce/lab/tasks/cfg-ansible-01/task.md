---
id: cfg-ansible-01
title: Write ansible.cfg and a static inventory from nothing
domain: configure
competency: cfg-ansible
host: cp1
minutes: 15
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Ansible configuration settings
    url: https://docs.ansible.com/ansible/latest/reference_appendices/config.html
  - label: How to build your inventory
    url: https://docs.ansible.com/ansible/latest/inventory_guide/intro_inventory.html
---

## Task

Work on `cp1` in `/home/student/rhce/cfg-ansible-01`. The folder is empty.

Create a configuration file `ansible.cfg` there so that every Ansible command started in this folder:

1. uses the file `inventory` in the same folder,
2. connects to the managed nodes as the user `student`,
3. does not ask about unknown SSH host keys,
4. runs at most `8` hosts in parallel,
5. becomes `root` with `sudo` for every task, without asking for a password.

Create the static inventory file `inventory` with:

1. a group `zinc_app` that holds only `w1`,
2. a group `zinc_data` that holds only `w2`,
3. a group `zinc_site` whose members are the two groups above (not the hosts listed again),
4. the variable `zinc_port` with the value `8443` on the host `w2` only.

No playbook is needed. An ad hoc command such as `ansible all -a id` must then answer from both nodes as `root`.

## Hints

### Hint 1

`ansible-config init --disabled` prints every setting with its section and an explanation; `ansible-config list` does the same in another form. You need the sections `[defaults]` and `[privilege_escalation]`. `ansible --version` shows which configuration file is in use.

### Hint 2

In an INI inventory a group of groups is written as `[parent:children]` with one group name per line. A host variable goes on the host's own line: `host name=value`.

### Hint 3

Check your work with `ansible-config dump --only-changed`, `ansible-inventory --graph` and `ansible-inventory --host w2`.

## Checks

- ansible.cfg in the project folder is the configuration file in use
- The inventory setting points at the file inventory in the project folder
- remote_user is student and forks is 8
- Privilege escalation is on by default
- The group zinc_app holds only w1 and the group zinc_data holds only w2
- The group zinc_site has the child groups zinc_app and zinc_data
- w2 has the host variable zinc_port with the value 8443 and w1 does not have it
- An ad hoc id command reaches both nodes and runs as root

## Solution

`ansible.cfg`:

```ini
[defaults]
inventory = ./inventory
remote_user = student
host_key_checking = False
forks = 8

[privilege_escalation]
become = True
become_method = sudo
become_user = root
become_ask_pass = False
```

`inventory`:

```ini
[zinc_app]
w1

[zinc_data]
w2 zinc_port=8443

[zinc_site:children]
zinc_app
zinc_data
```

```bash
cd ~/rhce/cfg-ansible-01
ansible --version                      # "config file = .../cfg-ansible-01/ansible.cfg"
ansible-config dump --only-changed
ansible-inventory --graph
ansible-inventory --host w2
ansible all -a id
```

Why it works: Ansible reads only one configuration file, the first it finds in this order: the path in `ANSIBLE_CONFIG`, `./ansible.cfg` in the current directory, `~/.ansible.cfg`, `/etc/ansible/ansible.cfg`. A project file therefore wins over the system file, but only when you start the command inside the folder. `[zinc_site:children]` makes a group out of groups, so a host added to `zinc_app` later is in `zinc_site` without further work. A variable on the host line belongs to that host alone.

Not verified on a real machine: the exact line format of `ansible-config dump --only-changed` in ansible-core 2.16 (the checks expect lines that start with `DEFAULT_HOST_LIST`, `DEFAULT_REMOTE_USER`, `DEFAULT_FORKS` and `DEFAULT_BECOME`).
