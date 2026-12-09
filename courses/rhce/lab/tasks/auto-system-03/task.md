---
id: auto-system-03
title: Users from a list, by job and group, with vaulted passwords
domain: automate
competency: auto-system
host: cp1
minutes: 25
difficulty: 3
kind: build
snapshot: false
docs:
  - label: ansible.builtin.user module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/user_module.html
  - label: Protecting sensitive data with Ansible Vault
    url: https://docs.ansible.com/ansible/latest/vault_guide/index.html
---

## Task

Work on `cp1` in `/home/student/rhce/auto-system-03`. The folder holds an `ansible.cfg`, an `inventory` with the groups `dev` and `prod`, the variable file `vars/users.yml` (the list `saffron_users`; every entry has `name`, `uid` and `job`) and the vault password file `vault-pass.txt`. Do not change these files.

1. Create the variable file `locker.yml`, encrypted with Ansible Vault using the password in `vault-pass.txt`. It defines:
   - `saffron_dev_password`: `Dev-Saffron-7`
   - `saffron_mgr_password`: `Mgr-Saffron-9`
2. Create the playbook `users.yml`. It uses `vars/users.yml` and `locker.yml` and gives this result:
   - On hosts in `dev`: the group `saffrondev` exists. Every user whose job is `developer` exists with the UID from the list, with `saffrondev` as a supplementary group and with the password `saffron_dev_password`.
   - On hosts in `prod`: the group `saffronmgr` exists. Every user whose job is `manager` exists with the UID from the list, with `saffronmgr` as a supplementary group and with the password `saffron_mgr_password`.
   - Passwords are stored as SHA-512 hashes.
   - A user with any other job is created nowhere, and no user is created on the wrong group of hosts.
3. Run the playbook with `vault-pass.txt`, without typing a password.

The playbook must not contain a user name or a clear-text password.

## Hints

### Hint 1

`ansible-vault create --vault-password-file vault-pass.txt locker.yml` opens an editor and encrypts what you save. A play loads several variable files with a list under `vars_files:`.

### Hint 2

Two plays, one per group of hosts. In each, loop over the whole list and let a condition pick the entries: `loop: "{{ saffron_users }}"` together with `when: item.job == 'developer'`. With a loop, `when` is tested once per item.

### Hint 3

The `password` parameter of `ansible.builtin.user` wants a hash: `"{{ saffron_dev_password | password_hash('sha512') }}"`. Add `update_password: on_create`, or every run writes a new hash with a new salt. `groups:` with `append: true` adds a supplementary group.

## Checks

- locker.yml is encrypted with Ansible Vault and no file of the project folder holds a clear-text password
- locker.yml opens with vault-pass.txt and defines saffron_dev_password and saffron_mgr_password
- users.yml passes the syntax check with the vault password file
- users.yml takes the users from vars/users.yml and does not name them itself
- turmeric (UID 4501) and cinnamon (UID 4503) exist on the dev host and are members of saffrondev
- coriander (UID 4502) and vanilla (UID 4504) exist on the prod host and are members of saffronmgr
- turmeric and cinnamon have a SHA-512 password hash on the dev host
- coriander and vanilla have a SHA-512 password hash on the prod host
- The dev host has no coriander, vanilla or mustard
- The prod host has no turmeric, cinnamon or mustard

## Solution

```bash
cd ~/rhce/auto-system-03
cat vars/users.yml
ansible-vault create --vault-password-file vault-pass.txt locker.yml
```

In the editor, type these two lines, then save and quit:

```yaml
saffron_dev_password: Dev-Saffron-7
saffron_mgr_password: Mgr-Saffron-9
```

`users.yml`:

```yaml
---
- name: Developers on the dev hosts
  hosts: dev
  vars_files:
    - vars/users.yml
    - locker.yml
  tasks:
    - name: Create the developer group
      ansible.builtin.group:
        name: saffrondev
        state: present

    - name: Create the developers
      ansible.builtin.user:
        name: "{{ item.name }}"
        uid: "{{ item.uid }}"
        groups: saffrondev
        append: true
        password: "{{ saffron_dev_password | password_hash('sha512') }}"
        update_password: on_create
        state: present
      loop: "{{ saffron_users }}"
      when: item.job == 'developer'

- name: Managers on the prod hosts
  hosts: prod
  vars_files:
    - vars/users.yml
    - locker.yml
  tasks:
    - name: Create the manager group
      ansible.builtin.group:
        name: saffronmgr
        state: present

    - name: Create the managers
      ansible.builtin.user:
        name: "{{ item.name }}"
        uid: "{{ item.uid }}"
        groups: saffronmgr
        append: true
        password: "{{ saffron_mgr_password | password_hash('sha512') }}"
        update_password: on_create
        state: present
      loop: "{{ saffron_users }}"
      when: item.job == 'manager'
```

```bash
ansible-playbook --syntax-check --vault-password-file vault-pass.txt users.yml
ansible-playbook --vault-password-file vault-pass.txt users.yml
ansible dev -a "id turmeric"
ansible prod -a "id vanilla"
```

Why it works: `hosts:` decides where a play runs, so the developers can only appear on `dev` and the managers only on `prod`. Inside a play the loop walks the whole list and `when` is evaluated for every item, so entries with another job are skipped ("skipping" in the output) and the auditor in the list is created nowhere. The list stays in `vars/users.yml`: a new developer there needs no change in the playbook. `vars_files` loads the encrypted file like any other; Ansible sees the `$ANSIBLE_VAULT` header and decrypts it in memory with the password from `--vault-password-file`. `/etc/shadow` holds hashes, so the clear-text value goes through `password_hash('sha512')`, which gives a string that starts with `$6$`. One play with `hosts: all` and conditions such as `inventory_hostname in groups['dev']` gives the same result; two plays are easier to read.

Not verified on a real machine: `password_hash('sha512')` runs on the control node and, without the Python package `passlib`, uses Python's `crypt` module. That module exists in Python 3.12 (the system Python of the RHEL 10 family) but is deprecated, so a deprecation warning is possible. If the filter fails, create each hash once with `openssl passwd -6` and store the hashes in `locker.yml` instead. The Unix groups are named `saffrondev` and `saffronmgr` here; a real exam would call them something like `devops` and `opsmgr`.
