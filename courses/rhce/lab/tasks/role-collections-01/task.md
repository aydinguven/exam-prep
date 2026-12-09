---
id: role-collections-01
title: Install a collection from a requirements file and use it
domain: roles
competency: role-collections
host: cp1
minutes: 15
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Installing collections
    url: https://docs.ansible.com/ansible/latest/collections_guide/collections_installing.html
  - label: Using collections in a playbook
    url: https://docs.ansible.com/ansible/latest/collections_guide/collections_using_playbooks.html
---

## Task

Work on `cp1` in `/home/student/rhce/role-collections-01`. The folder holds an `ansible.cfg` and an `inventory` with the group `alloys` (both managed nodes). A Content Collection named `gallium.tools` is waiting as a tarball: `/opt/rhce/role-collections-01/gallium-tools-1.0.0.tar.gz`.

1. Write a file `requirements.yml` that lists this tarball as a collection to install.
2. Install the collection from the requirements file into the directory `collections` of the project folder.
3. The collection contains a role named `stamp`. Find out which variable it takes. Write a playbook `gallium.yml` that applies the role, called by its fully qualified name, to all hosts so that `/etc/gallium-stamp` on every managed node contains the line `stamp=forged`.
4. Run the playbook.

## Hints

### Hint 1

A requirements file for collections has the top-level key `collections:` with a list under it. An entry can be a name on Galaxy or, with `type: file`, the path of a tarball. `ansible-galaxy collection install --help` shows the options for the file and the target path.

### Hint 2

`ansible-galaxy collection install -r requirements.yml -p collections` unpacks it to `collections/ansible_collections/gallium/tools/`. Look into `roles/stamp/defaults/main.yml` and `roles/stamp/tasks/main.yml` there.

### Hint 3

Content from a collection is addressed as `<namespace>.<collection>.<name>`: the role is `gallium.tools.stamp`. A directory `collections` next to the playbook is searched automatically, so `ansible.cfg` needs no change.

## Checks

- requirements.yml lists the tarball gallium-tools-1.0.0.tar.gz under the key collections
- The collection gallium.tools is installed under collections in the project folder
- gallium.yml passes the syntax check
- gallium.yml refers to the role by its full name gallium.tools.stamp
- /etc/gallium-stamp on both nodes holds the line stamp=forged

## Solution

`requirements.yml`:

```yaml
---
collections:
  - name: /opt/rhce/role-collections-01/gallium-tools-1.0.0.tar.gz
    type: file
```

```bash
cd ~/rhce/role-collections-01
ansible-galaxy collection install -r requirements.yml -p collections
ls collections/ansible_collections/gallium/tools/roles/stamp
cat collections/ansible_collections/gallium/tools/roles/stamp/defaults/main.yml
```

`gallium.yml`:

```yaml
---
- name: Stamp every node with the gallium.tools collection
  hosts: all
  roles:
    - role: gallium.tools.stamp
      vars:
        gallium_stamp_text: forged
```

```bash
ansible-playbook --syntax-check gallium.yml
ansible-playbook gallium.yml
```

Why it works: a collection is a package of modules, roles and plugins under a two-part name, `namespace.collection`. `ansible-galaxy collection install` puts it under `<path>/ansible_collections/<namespace>/<collection>/`, and Ansible finds collections in a `collections` directory next to the playbook, then in the configured `collections_path` (`~/.ansible/collections` and `/usr/share/ansible/collections`, where `ansible.posix` and `community.general` live in this lab). The fully qualified name tells Ansible exactly where the role comes from. The command prints a warning that `./collections` is not in the configured paths; for a playbook in the same folder that does not matter. On the exam the same file usually has entries with a `name` such as `community.general` and perhaps a `version`; the install command is the same.

Not verified on a real machine: that the setup script's `ansible-galaxy collection init` plus `build` produces an installable tarball with ansible-core 2.16 without further edits to `galaxy.yml`; that installing a local tarball without dependencies works with no connection to Galaxy (if it tries to connect, add `--offline`); and that `ansible-playbook --syntax-check` resolves a role from the playbook-adjacent `collections` directory.
