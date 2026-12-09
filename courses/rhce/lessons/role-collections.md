---
id: role-collections
title: Install and use Content Collections
domain: roles
competency: role-collections
order: 2
minutes: 20
---

## The idea

`ansible-core` contains only the modules of one collection, `ansible.builtin`: packages, services, files, users and the like. Everything else is delivered in **Ansible Content Collections**. A collection is a package with a two-part name, `namespace.collection`, that can hold modules, roles, filters and other plugins that belong together.

| Collection | What you take from it in this course |
|---|---|
| `ansible.builtin` | part of `ansible-core`, always there |
| `ansible.posix` | `firewalld`, `mount`, `authorized_key`, `selinux`, `seboolean`, `at` |
| `community.general` | `lvg`, `lvol`, `parted`, `filesystem`, `archive`, `sefcontext` |
| `redhat.rhel_system_roles` | the system roles in collection form |

Content is addressed by its **fully qualified collection name**: `ansible.posix.firewalld` is the module `firewalld` in the collection `posix` of the namespace `ansible`. A role in a collection is named the same way: `gallium.tools.stamp`.

The Red Hat objectives name no collections. On the exam you are told which to install and from where. What matters is the procedure: install, find the module, read its documentation, use it.

## See what is installed

```bash
ansible-galaxy collection list                 # all collections, per search path
ansible-galaxy collection list ansible.posix   # one collection and its version
ansible-doc -l ansible.posix                   # the modules in it
ansible-doc ansible.posix.firewalld            # documentation of one module
ansible-navigator collections                  # the same, as a browsable list
```

Ansible searches a directory `collections/` next to the playbook first, then the `collections_path` from `ansible.cfg`. The default is `~/.ansible/collections` and `/usr/share/ansible/collections`. On disk a collection always sits under `<path>/ansible_collections/<namespace>/<collection>/`.

## Install collections

```bash
ansible-galaxy collection install community.general                 # from the configured server
ansible-galaxy collection install community.general -p collections  # into the project
ansible-galaxy collection install ./gallium-tools-1.0.0.tar.gz -p collections
ansible-galaxy collection install -r requirements.yml -p collections
```

A requirements file for collections has the top-level key `collections`:

```yaml
---
collections:
  - name: ansible.posix
  - name: community.general
    version: ">=9.0.0"
  - name: /opt/rhce/role-collections-01/gallium-tools-1.0.0.tar.gz
    type: file
  - name: https://git.example.com/team/acme.tools.git
    type: git
    version: main
```

`name` is a collection name, a path or a URL; `type` says which (`galaxy` is the default, `file` for a tarball, `git`, `url`); `version` is optional. The same file may also carry a key `roles:` with a list in the format from the roles lesson. Then install each kind with its own command (`ansible-galaxy role install -r ...` and `ansible-galaxy collection install -r ...`), which always works.

Without `-p`, collections go to the first directory of `collections_path`, normally `~/.ansible/collections`. Setting the path in `ansible.cfg` makes the install location and the search location the same:

```ini
[defaults]
collections_path = ./collections:/usr/share/ansible/collections
```

The server that `ansible-galaxy` downloads from is set in the `[galaxy]` section of `ansible.cfg` (`server_list` and one section per server). If the exam uses a private server, the instructions say so. The comments in the output of `ansible-config init --disabled` show the format.

## Use a collection in a playbook

```yaml
---
- name: Use modules and a role from collections
  hosts: web
  tasks:
    - name: Open a port
      ansible.posix.firewalld:
        port: 8080/tcp
        state: enabled
        permanent: true
        immediate: true

    - name: Pack the logs
      community.general.archive:
        path: /var/log/httpd
        dest: /tmp/httpd-logs.tar.gz
        format: gz

    - name: Apply a role that lives in a collection
      ansible.builtin.include_role:
        name: gallium.tools.stamp
      vars:
        gallium_stamp_text: forged
```

Under `roles:` at play level the same role is written `- role: gallium.tools.stamp`.

A play can declare `collections:` with a list of names, which lets you write short module names. Do not rely on it: fully qualified names work everywhere, including inside roles, and leave no doubt about which module runs.

The system roles exist in both forms. `rhel-system-roles.timesync` is a classic role in `/usr/share/ansible/roles`. `redhat.rhel_system_roles.timesync` is the same role inside a collection. Run `ansible-galaxy collection list` to see whether the collection is present on your machine and under which name, and use whichever form the task asks for.

## Find a module you have never used

This is an objective of its own: obtain content from a collection and use it.

1. Search by keyword: `ansible-doc -l | grep -i <keyword>`. With the navigator: `ansible-navigator collections`, open the collection, read its list of modules.
2. Read the page: `ansible-doc <full.module.name>` or `ansible-navigator doc <full.module.name> -m stdout`. Required parameters are marked with `=`.
3. Copy a task from the EXAMPLES section and adapt it.
4. Read the "requirements" lines near the top of the page: many modules need a package on the **managed node**, such as `python3-firewall` for `ansible.posix.firewalld` or `lvm2` for the LVM modules. Install it with `ansible.builtin.dnf` in an earlier task.

## Exam traps

- Collections and roles are installed by different subcommands: `ansible-galaxy collection install` and `ansible-galaxy role install`. A collections file given to the role command fails or installs nothing.
- The requirements file needs the key `collections:`. A bare list is the format for roles, and the collection command does not accept it.
- A collection installed in `~/.ansible/collections` cannot be seen from inside an execution environment. Install it into `./collections` in the project folder, which the navigator mounts into the container.
- `ansible-galaxy collection install -p collections` prints a warning that the path is not in the configured `collections_path`. For a playbook in the same folder that is harmless.
- "couldn't resolve module/action" means the collection is missing or the name is misspelled. Check with `ansible-galaxy collection list`.
- `ansible.builtin.firewalld` and `ansible.builtin.mount` do not exist. Both modules are in `ansible.posix`.
- A newer copy of a collection in the project folder hides the system copy for playbooks in that folder. Parameters can differ between versions: read the documentation of the copy you run.

## Find it on the system

- `ansible-galaxy collection --help`, `ansible-galaxy collection install --help`
- `ansible-galaxy collection list`
- `ansible-doc -l <namespace.collection>` and `ansible-doc <module>`
- `ansible-navigator collections`, `ansible-navigator doc <module> -m stdout`
- `ls /usr/share/ansible/collections/ansible_collections/`
- `ansible-config dump | grep -i collections_path`

## Try it

On `cp1`, as `student`. Read-only: nothing is installed.

```bash
ansible-galaxy collection list
ansible-doc -l ansible.posix
ansible-doc -l community.general | grep -i -e lvg -e lvol -e parted -e filesystem -e archive
ansible-doc ansible.posix.firewalld | grep -i -A4 requirements
ansible-doc -s ansible.posix.mount
ls /usr/share/ansible/collections/ansible_collections/
ansible-navigator doc community.general.archive -m stdout | head -n 30
ansible-config dump | grep -i collections_path
```

Then do the task for this topic.
