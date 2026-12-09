---
id: cfg-ansible
title: ansible.cfg, ansible-navigator.yml and static inventories
domain: configure
competency: cfg-ansible
order: 1
minutes: 25
---

## The idea

Three small files decide how Ansible behaves in a project folder:

- `ansible.cfg` tells Ansible itself where the inventory is, which user logs in on the managed nodes and whether to become root.
- `inventory` lists the managed nodes and their groups. A **static** inventory is a plain file you write by hand, as opposed to one produced by a script.
- `ansible-navigator.yml` holds the settings of the `ansible-navigator` tool, which is a front end that starts Ansible for you.

On the exam you get a working directory and are told to put all three there. Almost every later task depends on them, so a mistake here costs points everywhere.

## Create and modify ansible.cfg

Ansible uses the first configuration file it finds, in this order, and ignores the rest:

1. the file named in the environment variable `ANSIBLE_CONFIG`
2. `./ansible.cfg` in the current directory
3. `~/.ansible.cfg`
4. `/etc/ansible/ansible.cfg`

Files are not merged. If you are in the wrong directory, you get a different configuration. `ansible --version` prints the `config file` in use: check it first when something behaves oddly.

```ini
[defaults]
inventory = ./inventory
remote_user = student
host_key_checking = False
roles_path = ./roles:/usr/share/ansible/roles
collections_path = ./collections:/usr/share/ansible/collections
forks = 10

[privilege_escalation]
become = True
become_method = sudo
become_user = root
become_ask_pass = False
```

| Setting | Meaning |
|---|---|
| `inventory` | Inventory file or directory used when `-i` is not given |
| `remote_user` | The user Ansible logs in as over SSH |
| `host_key_checking` | `False` skips the "unknown host key" question on first contact |
| `roles_path`, `collections_path` | Where roles and collections are searched and installed |
| `become` | `True` runs every task as another user, by default `root` |
| `become_ask_pass` | `True` asks for the sudo password at the start of a run |

You do not have to remember the names. `ansible-config init --disabled > ansible.cfg` writes a complete file with every setting commented out, and `ansible-config list` describes each one. `ansible-config dump --only-changed` shows what your file changed.

## Create a static inventory with groups

```ini
w1

[web]
w1

[db]
w2 ansible_host=192.168.1.233

[lab:children]
web
db

[db:vars]
db_port=5432
```

- Hosts without a group go at the top, before the first `[group]` line.
- `[lab:children]` makes a group out of other groups.
- `[db:vars]` sets variables for every host in `db`. A variable after a host name applies to that host only.
- `server[01:20].example.com` is a range: twenty hosts in one line. `w[1:2]` means `w1` and `w2`.
- A host can be in several groups. Every host is in `all`.

Connection variables you may need: `ansible_host` (the address to connect to when the inventory name does not resolve), `ansible_user`, `ansible_port`, `ansible_connection=local` (for the control node itself).

Variables are easier to maintain in files than in the inventory. Ansible reads `group_vars/<group>.yml` and `host_vars/<host>.yml` next to the inventory file automatically:

```yaml
---
# group_vars/web.yml
http_port: 8080
```

Check what Ansible understood:

```bash
ansible-inventory --graph              # groups and hosts as a tree
ansible-inventory --list               # everything, with variables, as JSON
ansible-inventory --host w2            # variables of one host
ansible web --list-hosts               # which hosts a pattern selects
ansible 'lab:!db' --list-hosts         # in lab but not in db
```

## Modify ansible-navigator.yml

`ansible-navigator` reads one settings file. It looks for the path in `ANSIBLE_NAVIGATOR_CONFIG`, then for `ansible-navigator.yml` in the current directory, then for `~/.ansible-navigator.yml` in your home directory (note the leading dot there only). As with `ansible.cfg`, the first one found is used alone.

```yaml
---
ansible-navigator:
  ansible:
    inventory:
      entries:
        - inventory
  execution-environment:
    enabled: false
  mode: stdout
  playbook-artifact:
    enable: false
```

- Everything sits under the single top-level key `ansible-navigator`.
- `execution-environment` controls the container image that the navigator runs Ansible in. The lesson on running playbooks explains it. In this lab it must be `enabled: false`, because there is no image.
- `mode: stdout` prints output like `ansible-playbook`. The default, `interactive`, opens a text interface.
- `playbook-artifact` controls the JSON file the navigator writes after each run.
- `ansible: inventory: entries` is a list of inventory files, so you do not need `-i`.

Settings that belong to Ansible (`remote_user`, `become`) stay in `ansible.cfg`. The navigator picks up the `ansible.cfg` in the project folder as well.

```bash
ansible-navigator settings --sample        # a commented example of every key
ansible-navigator settings --effective     # values in force and where they come from
ansible-navigator inventory --graph -m stdout
ansible-navigator config dump -m stdout    # the ansible.cfg view through the navigator
```

The objective "use ansible-navigator to create inventories and configure the Ansible environment" comes down to these commands plus the settings file. The exact option names can differ between navigator versions: `ansible-navigator --help` and `ansible-navigator settings --help` are on the exam system.

## Exam traps

- The key is `enabled` under `execution-environment` but `enable` under `playbook-artifact`. Copy from `settings --sample` instead of typing from memory.
- A project `ansible-navigator.yml` replaces `~/.ansible-navigator.yml`. In this lab a project file must repeat `enabled: false` or the navigator tries to pull an image.
- `ansible.cfg` only counts in the directory you run from. `cd` into the project first.
- Ansible ignores an `ansible.cfg` in a directory that is writable by everyone, with a warning. Do not `chmod 777` the project folder.
- In INI inventories, values in `[group:vars]` are strings. Put real lists and numbers in `group_vars` files.
- `become = True` belongs under `[privilege_escalation]`. Under `[defaults]` it is silently ignored.
- `roles_path` and `collections_path` replace the defaults. With `roles_path = ./roles` alone, the system roles in `/usr/share/ansible/roles` are no longer found.
- A group name with a dash (`web-servers`) draws a warning. Use an underscore.

## Find it on the system

- `ansible-config init --disabled`, `ansible-config list`, `ansible-config dump --only-changed`
- `ansible-navigator settings --sample` and `--effective`
- `ansible-doc -t inventory ansible.builtin.ini` documents the INI inventory format, with examples
- `ansible-inventory --help`

## Try it

On `cp1`, as `student`:

```bash
mkdir ~/try-cfg && cd ~/try-cfg
cat > ansible.cfg <<'EOF'
[defaults]
inventory = ./inventory
remote_user = student
host_key_checking = False

[privilege_escalation]
become = True
EOF
cat > inventory <<'EOF'
[web]
w1

[db]
w2

[lab:children]
web
db
EOF
ansible --version | grep 'config file'
ansible-config dump --only-changed
ansible-inventory --graph
ansible lab -m ansible.builtin.command -a id
ansible-navigator settings --effective -m stdout | head -n 40
cd ~ && rm -rf ~/try-cfg
```

The `id` command should answer `uid=0(root)` from both nodes. Then do the tasks for this topic.
