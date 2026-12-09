---
id: za-11
title: SELinux port label and boolean with the system role
domain: roles
competency: role-roles
host: cp1
minutes: 15
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Roles
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_reuse_roles.html
  - label: Automating system administration by using RHEL system roles
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/automating_system_administration_by_using_rhel_system_roles/index
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01. The RHEL system roles are installed in `/usr/share/ansible/roles`.

Write the playbook `tern.yml`. It uses the SELinux system role to bring every host in `prod`, and no other host, to this state:

- TCP port `17085` has the SELinux type `http_port_t`,
- the SELinux boolean `tftp_home_dir` is on, now and after a reboot.

The SELinux mode of the host is not changed: it stays enforcing. Run the playbook.

## Hints

### Hint 1

Every system role has a `README.md` with its variables and examples: `less /usr/share/ansible/roles/rhel-system-roles.selinux/README.md`. Search it for `selinux_ports` and `selinux_booleans`.

### Hint 2

Both variables are lists of dictionaries. A port entry has `ports`, `proto`, `setype` and `state`; a boolean entry has `name`, `state` and `persistent`. Leave `selinux_state` and `selinux_policy` out: then the role does not touch the mode.

### Hint 3

The play needs nothing but `hosts: prod`, the two variables under `vars:` and `roles:` with `rhel-system-roles.selinux`. Check on the host with `semanage port -l | grep 17085` and `getsebool tftp_home_dir`.

## Checks

- tern.yml passes the syntax check
- tern.yml uses the SELinux system role
- TCP port 17085 has the SELinux type http_port_t on w2
- The boolean tftp_home_dir is on in the running policy on w2
- The boolean tftp_home_dir is on persistently on w2
- SELinux is enforcing on w2 and w1 has neither the port label nor the boolean

## Solution

`tern.yml`:

```yaml
---
- name: SELinux settings through the system role
  hosts: prod
  vars:
    selinux_ports:
      - ports: "17085"
        proto: tcp
        setype: http_port_t
        state: present
    selinux_booleans:
      - name: tftp_home_dir
        state: true
        persistent: true
  roles:
    - role: rhel-system-roles.selinux
```

```bash
cd ~/rhce/exam-a
ansible-playbook --syntax-check tern.yml
ansible-playbook tern.yml
ansible-playbook tern.yml      # second run: changed=0
ansible prod -a "semanage port -l" | grep 17085
ansible prod -a "getsebool tftp_home_dir"
```

Why it works: a system role is an ordinary role that Red Hat ships and supports; you drive it with variables only and never read its tasks. Ansible finds it because `roles_path` in `ansible.cfg` names `/usr/share/ansible/roles` after the project's own `roles` directory. `selinux_ports` makes the role run the equivalent of `semanage port -a -t http_port_t -p tcp 17085`, and `selinux_booleans` with `persistent: true` the equivalent of `setsebool -P tftp_home_dir on`, each only when the host is not yet in that state. The role changes the SELinux mode only when `selinux_state` is set, so leaving it out keeps the host enforcing. The same role is also in the collection, as `redhat.rhel_system_roles.selinux`.

Not verified on a real machine: the variable layout of `selinux_ports` and `selinux_booleans` in the installed version of `rhel-system-roles.selinux` (check its README); that the boolean `tftp_home_dir` exists in the SELinux policy of the RHEL 10 family and is off by default; that port 17085 carries no SELinux label in the stock policy; and the output format of `semanage boolean -l` (`tftp_home_dir (on , on) ...`) that the persistence check looks for.
