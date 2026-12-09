---
id: za-06
title: Package repository definition on every host
domain: automate
competency: auto-system
host: cp1
minutes: 10
difficulty: 1
kind: build
snapshot: false
docs:
  - label: ansible.builtin.yum_repository module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/yum_repository_module.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01. Every host of the inventory has a local package repository in the directory `/srv/plover-repo`.

Write the playbook `plover.yml`. It brings every host of the inventory to this state:

- the file `/etc/yum.repos.d/plover.repo` defines one repository with the ID `plover`,
- its name (description) is `Plover local packages`,
- its base URL is `file:///srv/plover-repo`,
- it is enabled,
- GPG signature checking is off for it.

Run the playbook.

## Hints

### Hint 1

There is a module for repository definitions, so no template is needed: `ansible-doc -l | grep -i repo`.

### Hint 2

In `ansible.builtin.yum_repository`, `name` is the repository ID (and, unless `file` says otherwise, the name of the `.repo` file), while `description` becomes the `name =` line in the file.

### Hint 3

The remaining parameters are `baseurl`, `enabled: true` and `gpgcheck: false`. Afterwards `ansible all -a "dnf repolist"` must list `plover` on every host.

## Checks

- plover.yml passes the syntax check
- /etc/yum.repos.d/plover.repo on all three hosts defines the repository plover with the name Plover local packages
- The base URL of the repository is file:///srv/plover-repo on all three hosts
- The repository is enabled and its GPG check is off on all three hosts
- dnf reads the metadata of the repository plover on all three hosts

## Solution

`plover.yml`:

```yaml
---
- name: Local package repository
  hosts: all
  tasks:
    - name: Define the repository
      ansible.builtin.yum_repository:
        name: plover
        description: Plover local packages
        baseurl: file:///srv/plover-repo
        enabled: true
        gpgcheck: false
        state: present
```

```bash
cd ~/rhce/exam-a
ansible-playbook --syntax-check plover.yml
ansible-playbook plover.yml
ansible-playbook plover.yml      # second run: changed=0
ansible all -a "cat /etc/yum.repos.d/plover.repo"
ansible all -a "dnf repolist"
```

Why it works: a repository definition is an INI section in a file under `/etc/yum.repos.d`. The module writes that section from its parameters and compares it on the next run, so it changes nothing the second time. `name` gives both the section header `[plover]` and the file name `plover.repo`; `description` is the human-readable name. With `gpgcheck: false` packages from this repository are installed without a signature check, which is what a local repository without a key needs. A repository that is enabled but cannot be read makes every later `dnf` call on that host fail, so check with `dnf repolist` before going on.

Not verified on a real machine: that `createrepo_c` in the setup script accepts a directory without packages, and that `dnf -q --disablerepo="*" --enablerepo=plover makecache`, which the last check runs, succeeds for a repository without packages.
