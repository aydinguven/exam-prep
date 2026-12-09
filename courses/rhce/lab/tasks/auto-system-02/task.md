---
id: auto-system-02
title: Users from a list, a cron job and an SELinux boolean
domain: automate
competency: auto-system
host: cp1
minutes: 20
difficulty: 2
kind: build
snapshot: false
docs:
  - label: ansible.builtin.cron module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/cron_module.html
  - label: ansible.posix.seboolean module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/posix/seboolean_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/auto-system-02`. The folder holds an `ansible.cfg`, an `inventory` with the group `refinery` (both managed nodes) and a variable file `vars/users.yml` with the list `palladium_users`. Every entry has a `name` and a `comment`.

Write a playbook `accounts.yml` that brings every host in `refinery` to this state:

1. The group `palladium` exists.
2. Every user in `palladium_users` exists, with the comment from the list and with `palladium` as a supplementary group. The playbook must work unchanged when the list gets longer.
3. The user `rhodium` has a cron job named `palladium report` that runs `/usr/bin/logger palladium report` every day at 02:30.
4. The SELinux boolean `daemons_dump_core` is on, now and after a reboot.

Run the playbook. A second run must report no changes.

## Hints

### Hint 1

Load the list with `vars_files:` and repeat the user task with `loop: "{{ palladium_users }}"`. Each `item` is then a mapping, so the fields are `item.name` and `item.comment`.

### Hint 2

`ansible.builtin.cron` identifies a job by its `name` (written as a comment above the entry), which is what makes a second run find it again. `user:` selects whose crontab, `minute:` and `hour:` the time; fields you leave out stay `*`.

### Hint 3

`ansible-doc -l | grep -i seboolean`. The module takes `name`, `state: true` and `persistent: true`; without `persistent` the boolean is back to its old value after a reboot.

## Checks

- accounts.yml passes the syntax check
- accounts.yml takes the users from vars/users.yml and does not name them itself
- The group palladium exists on both nodes
- rhodium, osmium and ruthenium exist on both nodes and are members of palladium
- Each of the three users has the comment from the vars file on both nodes
- The crontab of rhodium runs /usr/bin/logger palladium report at 02:30 every day on both nodes
- The SELinux boolean daemons_dump_core is on now and persistently on both nodes

## Solution

`accounts.yml`:

```yaml
---
- name: Accounts, schedule and SELinux
  hosts: refinery
  vars_files:
    - vars/users.yml
  tasks:
    - name: Create the group
      ansible.builtin.group:
        name: palladium
        state: present

    - name: Create the users from the list
      ansible.builtin.user:
        name: "{{ item.name }}"
        comment: "{{ item.comment }}"
        groups: palladium
        append: true
        state: present
      loop: "{{ palladium_users }}"

    - name: Schedule the daily report
      ansible.builtin.cron:
        name: palladium report
        user: rhodium
        minute: "30"
        hour: "2"
        job: /usr/bin/logger palladium report

    - name: Let daemons write core files
      ansible.posix.seboolean:
        name: daemons_dump_core
        state: true
        persistent: true
```

```bash
cd ~/rhce/auto-system-02
ansible-playbook --syntax-check accounts.yml
ansible-playbook accounts.yml
ansible all -a "crontab -l -u rhodium"
ansible all -a "getsebool daemons_dump_core"
```

Why it works: the loop runs the user task once per list entry, so the playbook does not change when the list does; the cron task may name `rhodium` because the task statement does. The group task comes first because a user cannot join a group that does not exist. `ansible.builtin.cron` writes `#Ansible: palladium report` above the entry and looks for that marker on the next run, so the job is updated in place instead of added twice. `persistent: true` is what `setsebool -P` does: it stores the value in the policy, not only in the running kernel.

Not verified on a real machine: that the boolean `daemons_dump_core` exists in the SELinux policy of the RHEL 10 family (check with `getsebool -a | grep dump` on a node).
