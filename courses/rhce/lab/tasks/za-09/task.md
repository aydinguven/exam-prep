---
id: za-09
title: Install a role and a collection from a requirements file
domain: roles
competency: role-collections
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Installing roles and collections from the same requirements.yml file
    url: https://docs.ansible.com/ansible/latest/galaxy/user_guide.html
  - label: Installing collections
    url: https://docs.ansible.com/ansible/latest/collections_guide/collections_installing.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01. Two files are provided in `/opt/rhce/za-09`. Ansible Galaxy is not to be used.

1. Write `requirements.yml` in the project directory. It lists:
   - the role in the tarball `/opt/rhce/za-09/gannet-note-1.0.0.tar.gz`, to be installed under the name `gannet`,
   - the collection in the tarball `/opt/rhce/za-09/gannet-toolkit-1.0.0.tar.gz`.
2. Install both from `requirements.yml`: the role into `roles` and the collection into `collections` in the project directory. Nothing is installed into your home directory.

A later task uses the role `gannet`.

## Hints

### Hint 1

One requirements file can have two top-level keys, `roles:` and `collections:`, each with a list. `ansible-galaxy role install --help` and `ansible-galaxy collection install --help` show the options for a requirements file and for the target path.

### Hint 2

A role entry has `src` (where it comes from: here the path of the tarball) and `name` (what the directory under `roles` is called). A collection entry has `name` (here the path of the tarball) and `type: file`.

### Hint 3

`ansible-galaxy role install -r requirements.yml -p roles` and `ansible-galaxy collection install -r requirements.yml -p collections`. Check with `ansible-galaxy role list` and `ansible-galaxy collection list`.

## Checks

- requirements.yml lists the role tarball under the key roles with the name gannet
- requirements.yml lists the collection tarball under the key collections
- The role is installed as roles/gannet in the project directory
- The collection gannet.toolkit is installed under collections in the project directory
- Neither the role nor the collection is installed in the home directory of the user
- ansible-galaxy started in the project directory lists the role gannet and the collection gannet.toolkit

## Solution

`requirements.yml`:

```yaml
---
roles:
  - name: gannet
    src: /opt/rhce/za-09/gannet-note-1.0.0.tar.gz

collections:
  - name: /opt/rhce/za-09/gannet-toolkit-1.0.0.tar.gz
    type: file
```

```bash
cd ~/rhce/exam-a
ansible-galaxy role install -r requirements.yml -p roles
ansible-galaxy collection install -r requirements.yml -p collections
ansible-galaxy role list
ansible-galaxy collection list gannet.toolkit
cat roles/gannet/defaults/main.yml
```

Why it works: `ansible-galaxy role install -r` reads the `roles:` list and `ansible-galaxy collection install -r` the `collections:` list of the same file. For a role, `src` says where to fetch it and `name` what to call it locally, so the tarball `gannet-note-1.0.0.tar.gz` ends up as `roles/gannet`, and playbooks refer to it as `gannet`. A collection keeps the name stored inside it and unpacks into `collections/ansible_collections/gannet/toolkit/`. `-p` names the target directory; without it the first entry of `roles_path` and `collections_path` from `ansible.cfg` is used, which za-01 set to the same two directories. Read `defaults/main.yml` of a role you did not write before using it: it shows the variables it takes.

Not verified on a real machine: that `ansible-galaxy role install` in ansible-core 2.16 accepts a plain local path to a `.tar.gz` as `src` (if it does not, write `src: file:///opt/rhce/za-09/gannet-note-1.0.0.tar.gz`); that the setup script's `ansible-galaxy collection init` plus `build` gives an installable tarball without edits to `galaxy.yml`; that installing a local collection tarball without dependencies needs no connection to Galaxy (if it tries to connect, add `--offline`); and the output format of `ansible-galaxy role list` (`- gannet, ...`) that the last check looks for.
