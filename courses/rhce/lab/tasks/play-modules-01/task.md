---
id: play-modules-01
title: Bring up a web server on the web group
domain: plays
competency: play-modules
host: cp1
minutes: 15
difficulty: 1
kind: build
snapshot: false
docs:
  - label: ansible.builtin.dnf module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/dnf_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/play-modules-01`. The folder already holds an `ansible.cfg` and an `inventory` with two groups: `web` and `db`.

Write a playbook named `web.yml` that brings every host in group `web`, and no other host, to this state:

1. The package `httpd` is installed.
2. The service `httpd` is running and starts at boot.
3. The file `/var/www/html/index.html` contains exactly the line `Served by Ansible`.
4. The firewall allows the `http` service, now and after a reboot.

Run the playbook. Running it a second time must report no changes.

## Hints

### Hint 1

One play, `hosts: web`, four tasks. `ansible-doc -l | grep -i firewall` finds the firewall module; `ansible-doc <module>` shows its examples at the bottom.

### Hint 2

Package: `ansible.builtin.dnf`. Service: `ansible.builtin.service` with `state: started` and `enabled: true`. File content: `ansible.builtin.copy` with `content:`.

### Hint 3

`ansible.posix.firewalld` needs `service: http`, `state: enabled`, and both `permanent: true` and `immediate: true`. Without `immediate` the rule only applies after a reload.

## Checks

- web.yml passes the syntax check
- httpd is installed on the web host
- httpd is running and enabled on the web host
- index.html on the web host holds the line Served by Ansible
- The firewall on the web host allows http now and permanently
- The db host has no index.html from this playbook

## Solution

`web.yml`:

```yaml
---
- name: Web server
  hosts: web
  tasks:
    - name: Install httpd
      ansible.builtin.dnf:
        name: httpd
        state: present

    - name: Publish the page
      ansible.builtin.copy:
        content: "Served by Ansible\n"
        dest: /var/www/html/index.html
        mode: "0644"

    - name: Start httpd now and at boot
      ansible.builtin.service:
        name: httpd
        state: started
        enabled: true

    - name: Open the firewall for http
      ansible.posix.firewalld:
        service: http
        state: enabled
        permanent: true
        immediate: true
```

```bash
cd ~/rhce/play-modules-01
ansible-playbook --syntax-check web.yml
ansible-playbook web.yml
ansible-playbook web.yml      # second run: changed=0
```

Why it works: each module describes an end state, not a step, so a second run finds nothing to do. That is what "idempotent" means and what the exam grades: your playbook is run against fresh machines and must get them to the stated state. `become = True` in `ansible.cfg` makes every task run as root on the managed node. `hosts: web` limits the play to that group, so the `db` host is never touched.
