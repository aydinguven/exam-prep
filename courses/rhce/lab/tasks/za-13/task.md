---
id: za-13
title: Accounts from a list with passwords from the vault
domain: automate
competency: auto-system
host: cp1
minutes: 20
difficulty: 3
kind: build
snapshot: false
docs:
  - label: ansible.builtin.user module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/user_module.html
  - label: Loops
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_loops.html
  - label: Using filters to manipulate data
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_filters.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01. This task uses the vault file `avocet-vault.yml` and the password file `avocet-vault-pass` from za-12.

The directory holds the file `lark-users.yml`. It defines the list `lark_users`; every entry has a `name`, a `uid` and a `job` (`developer` or `manager`). Do not edit it.

Write the playbook `lark.yml`. It reads `lark-users.yml` and `avocet-vault.yml` and reaches this state:

1. On the hosts of `dev` and `test`: the group `lark_devs` exists, and every user of the list with the job `developer` exists with the UID from the list, is a member of the supplementary group `lark_devs`, and has the password in `avocet_dev_password`.
2. On the hosts of `prod`: the group `lark_mgrs` exists, and every user of the list with the job `manager` exists with the UID from the list, is a member of the supplementary group `lark_mgrs`, and has the password in `avocet_mgr_password`.
3. Passwords are stored as SHA-512 hashes.
4. Developers do not exist on the hosts of `prod`, managers do not exist on the hosts of `dev` and `test`.

The playbook names no user itself: it takes them from the list. Run it with:

```bash
ansible-playbook --vault-password-file avocet-vault-pass lark.yml
```

## Hints

### Hint 1

Two plays, one per kind of account, each with `vars_files:` for the two files. In each play: one task for the group, one task for the users that loops over `lark_users` and has a `when:` on `item.job`.

### Hint 2

The `password` parameter of `ansible.builtin.user` wants a hash, not the clear text. The filter `password_hash('sha512')` turns one into the other: `ansible-doc ansible.builtin.user` shows it in the description of `password`.

### Hint 3

`groups: lark_devs` with `append: true` adds a supplementary group and leaves the primary group alone. A hash made without a fixed salt is different on every run, so the task reports "changed" each time; `update_password: on_create` sets the password only when the account is created.

## Checks

- lark.yml passes the syntax check with the vault password file
- lark-users.yml is unchanged and lark.yml reads it and avocet-vault.yml and names no user itself
- robin and ibis exist on cp1 and w1 with the UIDs 3121 and 3123
- robin and ibis are members of the group lark_devs on cp1 and w1
- swift and stork exist on w2 with the UIDs 3122 and 3124 and are members of the group lark_mgrs
- The passwords of robin and ibis on cp1 and w1 are SHA-512 hashes of the developer password
- The passwords of swift and stork on w2 are SHA-512 hashes of the manager password
- robin exists on cp1 and swift on w2, w2 has no developers and cp1 and w1 have no managers

## Solution

`lark.yml`:

```yaml
---
- name: Developer accounts
  hosts: dev,test
  vars_files:
    - lark-users.yml
    - avocet-vault.yml
  tasks:
    - name: Create the group of the developers
      ansible.builtin.group:
        name: lark_devs
        state: present

    - name: Create the developers
      ansible.builtin.user:
        name: "{{ item.name }}"
        uid: "{{ item.uid }}"
        groups: lark_devs
        append: true
        password: "{{ avocet_dev_password | password_hash('sha512') }}"
        update_password: on_create
        state: present
      loop: "{{ lark_users }}"
      loop_control:
        label: "{{ item.name }}"
      when: item.job == 'developer'

- name: Manager accounts
  hosts: prod
  vars_files:
    - lark-users.yml
    - avocet-vault.yml
  tasks:
    - name: Create the group of the managers
      ansible.builtin.group:
        name: lark_mgrs
        state: present

    - name: Create the managers
      ansible.builtin.user:
        name: "{{ item.name }}"
        uid: "{{ item.uid }}"
        groups: lark_mgrs
        append: true
        password: "{{ avocet_mgr_password | password_hash('sha512') }}"
        update_password: on_create
        state: present
      loop: "{{ lark_users }}"
      loop_control:
        label: "{{ item.name }}"
      when: item.job == 'manager'
```

```bash
cd ~/rhce/exam-a
cat lark-users.yml
ansible-playbook --syntax-check --vault-password-file avocet-vault-pass lark.yml
ansible-playbook --vault-password-file avocet-vault-pass lark.yml
ansible-playbook --vault-password-file avocet-vault-pass lark.yml      # second run: changed=0
ansible all -a "id robin"
ansible all -a "id swift"
```

Why it works: `vars_files` loads both files into the play; the vault file is decrypted in memory with the password from `--vault-password-file`. `loop` runs the user task once per entry of the list, and `when` is evaluated for every entry, so each play creates only the accounts with its job. The `hosts:` line of each play decides where they are created. `password_hash('sha512')` runs on the control node and produces a hash that starts with `$6$`, which is what `/etc/shadow` stores; the clear text never reaches a file. Each call picks a new random salt, so without `update_password: on_create` the task would report "changed" on every run. The price: a wrong password from an earlier run is not corrected, so remove the account (`ansible all -m ansible.builtin.user -a "name=robin state=absent remove=true"`) before running again. `loop_control.label` keeps the output short.

Not verified on a real machine: that `password_hash('sha512')` works on the control node without the Python library `passlib` (it then uses the `crypt` module of Python 3.12); and that the checks can verify the stored hash with `python3 -c "import crypt ..."` on each host, which needs Python 3.12 or older there (the module was removed in Python 3.13).
