---
id: auto-system-01
title: Repository, package, service and firewall in one playbook
domain: automate
competency: auto-system
host: cp1
minutes: 20
difficulty: 2
kind: build
snapshot: false
docs:
  - label: ansible.builtin.yum_repository module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/yum_repository_module.html
  - label: ansible.posix.firewalld module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/posix/firewalld_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/auto-system-01`. The folder holds an `ansible.cfg` and an `inventory` with the group `transfer` (both managed nodes). Every managed node has a local package repository in the directory `/srv/platinum-repo`.

Write a playbook `system.yml` that brings every host in `transfer` to this state:

1. A repository definition in `/etc/yum.repos.d/platinum.repo`: repository id `platinum`, description `Platinum local repository`, base URL `file:///srv/platinum-repo`, enabled, GPG signature checking off.
2. The package `vsftpd` is installed.
3. The service `vsftpd` is running and starts at boot.
4. The firewall allows the `ftp` service, now and after a reboot.

Run the playbook. A second run must report no changes.

## Hints

### Hint 1

Four tasks, one module each. `ansible-doc -l | grep -i -e repo -e firewall` finds the two you may not know yet. Do not write the `.repo` file with `copy`: there is a module that manages repository definitions.

### Hint 2

`ansible.builtin.yum_repository`: `name` is the repository id and, unless you set `file`, also the file name without `.repo`. The text shown as the repository's name goes in `description`. `gpgcheck: false` and `enabled: true` are written out as given.

### Hint 3

`ansible.posix.firewalld` with `service: ftp`, `state: enabled`, `permanent: true` and `immediate: true`. `permanent` alone changes only the saved configuration, `immediate` alone only the running firewall.

## Checks

- system.yml passes the syntax check
- /etc/yum.repos.d/platinum.repo on both nodes defines the repository platinum with the base URL file:///srv/platinum-repo
- The repository platinum has GPG checking off and is enabled according to dnf on both nodes
- vsftpd is installed on both nodes
- vsftpd is running and enabled on both nodes
- The firewall allows the ftp service now and permanently on both nodes

## Solution

`system.yml`:

```yaml
---
- name: File transfer hosts
  hosts: transfer
  tasks:
    - name: Define the local repository
      ansible.builtin.yum_repository:
        name: platinum
        description: Platinum local repository
        baseurl: file:///srv/platinum-repo
        enabled: true
        gpgcheck: false

    - name: Install vsftpd
      ansible.builtin.dnf:
        name: vsftpd
        state: present

    - name: Start vsftpd now and at boot
      ansible.builtin.service:
        name: vsftpd
        state: started
        enabled: true

    - name: Open the firewall for ftp
      ansible.posix.firewalld:
        service: ftp
        state: enabled
        permanent: true
        immediate: true
```

```bash
cd ~/rhce/auto-system-01
ansible-playbook --syntax-check system.yml
ansible-playbook system.yml
ansible all -a "dnf -q repolist"
```

Why it works: `yum_repository` writes an INI section `[platinum]` into `/etc/yum.repos.d/platinum.repo`; `dnf` reads every `.repo` file there, so the repository is in use from the next `dnf` call on. The base URL is read on the managed node, which is why a `file://` path must exist there and not on `cp1`. The lab repository holds valid metadata but no packages, so `vsftpd` still comes from the system repositories; on the exam the repository you define is usually the one the packages come from, which makes the order of the tasks matter. The firewall task changes the running rules and the saved ones in one step.

Not verified on a real machine: that `vsftpd` starts with its packaged configuration on the RHEL 10 family (it listens on IPv6 by default, which needs IPv6 enabled on the node), and that `createrepo_c` in the setup script accepts a directory without packages.
