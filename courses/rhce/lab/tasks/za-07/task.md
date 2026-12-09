---
id: za-07
title: Packages by group, a service and a firewall port in one playbook
domain: plays
competency: play-modules
host: cp1
minutes: 15
difficulty: 2
kind: build
snapshot: false
docs:
  - label: ansible.builtin.dnf module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/dnf_module.html
  - label: ansible.posix.firewalld module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/posix/firewalld_module.html
  - label: Patterns, targeting hosts and groups
    url: https://docs.ansible.com/ansible/latest/inventory_guide/intro_patterns.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01.

Write one playbook, `puffin.yml`, that reaches this state and touches no host in `dev`:

1. The package `mtr` is installed on the hosts of `test` and of `prod`.
2. The package `nmap-ncat` is installed on the hosts of `test` only.
3. The package `at` is installed on the hosts of `prod` only.
4. On the hosts of `prod`, the service `atd` is running and starts at boot.
5. On the hosts of `prod`, the firewall allows TCP port `17081`, now and after a reboot.

Run the playbook. A second run must report no changes.

## Hints

### Hint 1

A playbook is a list of plays, and each play has its own `hosts:` line. Three short plays (both groups, `test`, `prod`) are easier to read than one play full of conditions.

### Hint 2

`hosts: test,prod` is the union of two groups. If you prefer one play, `when: inventory_hostname in groups['prod']` restricts a task to the members of a group.

### Hint 3

For the port, `ansible.posix.firewalld` takes `port: 17081/tcp` with `state: enabled`; `permanent: true` together with `immediate: true` covers "now and after a reboot". The service task needs `state: started` and `enabled: true`.

## Checks

- puffin.yml passes the syntax check
- mtr is installed on w1 and w2
- nmap-ncat is installed on w1 and not on w2
- at is installed on w2 and not on w1
- atd is running and enabled on w2
- The firewall on w2 allows port 17081/tcp now
- The firewall on w2 allows port 17081/tcp permanently and the firewall on w1 does not allow it

## Solution

`puffin.yml`:

```yaml
---
- name: Package for test and prod
  hosts: test,prod
  tasks:
    - name: Install mtr
      ansible.builtin.dnf:
        name: mtr
        state: present

- name: Package for test
  hosts: test
  tasks:
    - name: Install nmap-ncat
      ansible.builtin.dnf:
        name: nmap-ncat
        state: present

- name: Package, service and firewall port for prod
  hosts: prod
  tasks:
    - name: Install at
      ansible.builtin.dnf:
        name: at
        state: present

    - name: Start atd now and at boot
      ansible.builtin.service:
        name: atd
        state: started
        enabled: true

    - name: Open the port
      ansible.posix.firewalld:
        port: 17081/tcp
        state: enabled
        permanent: true
        immediate: true
```

```bash
cd ~/rhce/exam-a
ansible-playbook --syntax-check puffin.yml
ansible-playbook puffin.yml
ansible-playbook puffin.yml      # second run: changed=0
ansible test,prod -a "rpm -q mtr nmap-ncat at"
```

Why it works: every play maps a host pattern to a list of tasks, so "which hosts get what" is answered by the `hosts:` lines and the tasks stay free of conditions. `test,prod` is the union of both groups and leaves `cp1` out. Each module describes a state and checks it before acting: `dnf` with `state: present` installs only what is missing, `service` starts and enables only if needed, and `firewalld` writes the rule into the permanent configuration and, with `immediate: true`, into the running one. That is why the second run reports `changed=0`. The last command prints "not installed" for the package a host is not meant to have and therefore ends with a non-zero return code on purpose.

Not verified on a real machine: that `mtr`, `nmap-ncat` and `at` are in the RHEL 10 family repositories under these names and are not already part of the cloud image, and that `at` brings the unit `atd.service`.
