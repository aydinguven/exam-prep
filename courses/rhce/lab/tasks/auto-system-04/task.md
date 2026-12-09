---
id: auto-system-04
title: Packages, default target and a kernel parameter that depends on memory
domain: automate
competency: auto-system
host: cp1
minutes: 20
difficulty: 2
kind: build
snapshot: false
docs:
  - label: ansible.posix.sysctl module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/posix/sysctl_module.html
  - label: Conditionals
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_conditionals.html
---

## Task

Work on `cp1` in `/home/student/rhce/auto-system-04`. The folder holds an `ansible.cfg` and an `inventory` with the groups `dev` and `prod`. Every host has the variable `ginger_min_memory_mb` in the inventory. Do not change these files.

Create the playbook `baseline.yml` with this result:

1. On hosts in `dev` only: the packages `dos2unix` and `words` are installed, by one task.
2. On all hosts: the default systemd target is `multi-user.target`.
3. On hosts whose total memory in MB is at least their `ginger_min_memory_mb`: the kernel parameter `net.ipv4.tcp_keepalive_time` is `600`, now and after a reboot, set in the file `/etc/sysctl.d/90-ginger.conf`.
4. On every other host: that file is not written, and the host fails with the message `Not enough memory for the ginger settings`. Requirement 2 must still be met on such a host, and the other hosts must not be affected.

Run the playbook. One host is expected to end with `failed=1`.

## Hints

### Hint 1

Three small jobs. Packages: `ansible.builtin.dnf` takes a list under `name`. Kernel parameters: `ansible-doc -l | grep -i sysctl`. For the default target there is no module of its own: `systemctl set-default` only creates the symbolic link `/etc/systemd/system/default.target`, and a link is something `ansible.builtin.file` can manage.

### Hint 2

The memory of a host is the fact `ansible_facts['memtotal_mb']`. Compare it with the host's own limit: `when: ansible_facts['memtotal_mb'] >= ginger_min_memory_mb | int`. The task that reports the problem has the opposite condition and uses `ansible.builtin.fail` with `msg:`.

### Hint 3

A host that fails takes no further part in the play, so the order decides what it still gets: put the `fail` task last. Other hosts carry on regardless. `ansible.posix.sysctl` takes `name`, `value`, `sysctl_file` and `state: present`, and applies the value at once.

## Checks

- baseline.yml passes the syntax check
- baseline.yml compares the memory fact with ginger_min_memory_mb and holds the failure message
- dos2unix and words are installed on the dev host
- The prod host has neither dos2unix nor words
- The default target is multi-user.target on both nodes
- net.ipv4.tcp_keepalive_time is 600 on the dev host, now and in /etc/sysctl.d/90-ginger.conf
- The prod host has no /etc/sysctl.d/90-ginger.conf and its running value is not 600

## Solution

```bash
cd ~/rhce/auto-system-04
cat inventory
ansible all -m ansible.builtin.setup -a "filter=ansible_memtotal_mb"
```

`baseline.yml`:

```yaml
---
- name: Packages for the dev hosts
  hosts: dev
  tasks:
    - name: Install the tools
      ansible.builtin.dnf:
        name:
          - dos2unix
          - words
        state: present

- name: Baseline for all hosts
  hosts: all
  tasks:
    - name: Make multi-user.target the default target
      ansible.builtin.file:
        src: /usr/lib/systemd/system/multi-user.target
        dest: /etc/systemd/system/default.target
        state: link

    - name: Set the keepalive time where there is enough memory
      ansible.posix.sysctl:
        name: net.ipv4.tcp_keepalive_time
        value: "600"
        sysctl_file: /etc/sysctl.d/90-ginger.conf
        sysctl_set: true
        state: present
        reload: true
      when: ansible_facts['memtotal_mb'] >= ginger_min_memory_mb | int

    - name: Stop on hosts with too little memory
      ansible.builtin.fail:
        msg: Not enough memory for the ginger settings
      when: ansible_facts['memtotal_mb'] < ginger_min_memory_mb | int
```

```bash
ansible-playbook --syntax-check baseline.yml
ansible-playbook baseline.yml
ansible all -a "systemctl get-default"
ansible all -a "sysctl net.ipv4.tcp_keepalive_time"
```

Why it works: `hosts: dev` keeps the packages away from the other group, and one `dnf` task with a list installs them in a single transaction. A package group is installed by the same module with an `@` in front of the group name, for example `name: "@Development Tools"`; this task uses two small packages instead because the groups are large. `systemctl set-default multi-user.target` does nothing but point the link `/etc/systemd/system/default.target` at the unit file, so the `file` module with `state: link` gives the same result and reports "ok" on a second run. Each host compares its own memory fact with its own `ginger_min_memory_mb`, a host variable from the inventory, so the same two conditions give different answers per host. `sysctl` writes the line into the named file and loads it, which covers "now" and "after a reboot". `fail` marks only the host it runs on as failed; because it is the last task, that host already has its default target, and the other host finishes normally. The recap shows `failed=1` for one host, and `ansible-playbook` exits with a non-zero code: that is the stated result here, not a mistake.

Not verified on a real machine: that the packages `dos2unix` and `words` exist under these names in the RHEL 10 family repositories and are not part of the base image; that `ansible.posix.sysctl` writes the line as `net.ipv4.tcp_keepalive_time=600` (the check allows spaces around `=`); and that both lab VMs have more than 512 MB and less than 900000 MB of memory, which is what sends `w1` down one path and `w2` down the other.
