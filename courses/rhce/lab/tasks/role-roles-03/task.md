---
id: role-roles-03
title: Configure time synchronisation with a system role
domain: roles
competency: role-roles
host: cp1
minutes: 15
difficulty: 2
kind: build
snapshot: false
docs:
  - label: RHEL system roles
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/automating_system_administration_by_using_rhel_system_roles/index
  - label: Roles
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_reuse_roles.html
---

## Task

Work on `cp1` in `/home/student/rhce/role-roles-03`. The folder holds an `ansible.cfg` and an `inventory` with the group `clocks` (both managed nodes). The RHEL system roles are installed on `cp1` under `/usr/share/ansible/roles`.

Create the playbook `timesync.yml`. It uses the system role for time synchronisation on the hosts in `clocks` and gives this result:

1. Each host uses the NTP server `cp1`, with the option `iburst`.
2. The service `chronyd` is running and starts at boot.

Do not edit `/etc/chrony.conf` with a task of your own. Run the playbook.

`cp1` does not answer NTP requests in this lab, so the nodes will not actually synchronise. Only the configuration is checked.

## Hints

### Hint 1

`ls /usr/share/ansible/roles` lists the system roles. Every role has a `README.md` that documents its variables and ends with example playbooks: `less /usr/share/ansible/roles/rhel-system-roles.timesync/README.md`.

### Hint 2

A system role is configured only through its variables. The one you need here is a list, `timesync_ntp_servers`; every entry is a mapping with at least `hostname`.

### Hint 3

Set the variable under `vars:` in the play and name the role under `roles:`. `/usr/share/ansible/roles` is on the default role search path, so `rhel-system-roles.timesync` is found without installing anything.

## Checks

- timesync.yml passes the syntax check
- timesync.yml applies the timesync system role
- /etc/chrony.conf on both nodes has a server line for cp1 with iburst
- chronyd is enabled and running on both nodes

## Solution

```bash
cd ~/rhce/role-roles-03
ls /usr/share/ansible/roles
less /usr/share/ansible/roles/rhel-system-roles.timesync/README.md
```

`timesync.yml`:

```yaml
---
- name: Time synchronisation with the system role
  hosts: clocks
  vars:
    timesync_ntp_servers:
      - hostname: cp1
        iburst: true
  roles:
    - role: rhel-system-roles.timesync
```

```bash
ansible-playbook --syntax-check timesync.yml
ansible-playbook timesync.yml
ansible clocks -a "grep -E '^(server|pool)' /etc/chrony.conf"
ansible clocks -a "systemctl is-enabled chronyd"
```

Why it works: the role detects which time service the host uses (`chronyd` on RHEL 10), installs it if needed, writes `/etc/chrony.conf` from its own template and restarts the service through a handler. The template writes one `server` line per entry of `timesync_ntp_servers`, so the time sources of the packaged file are replaced by the ones you list. You never see the tasks: you read the README, set the documented variables and apply the role. The same role is also in the collection `redhat.rhel_system_roles`; `role: redhat.rhel_system_roles.timesync` is the other way to name it. On the exam, check the role's README on the machine rather than trusting your memory of a variable name.

Not verified on a real machine: the layout of `timesync_ntp_servers` (`hostname`, `iburst`) in the version of `rhel-system-roles` that the RHEL 10 family ships (check the README); that the role writes the entry as a line starting with `server cp1` that carries `iburst` (the check looks for exactly that); and that the collection is installed under the name `redhat.rhel_system_roles` on Rocky Linux and AlmaLinux (the role name `rhel-system-roles.timesync` does not depend on that).
