---
id: role-roles-02
title: Install a role from a requirements file and use a system role
domain: roles
competency: role-roles
host: cp1
minutes: 20
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Installing roles from a requirements file
    url: https://docs.ansible.com/ansible/latest/galaxy/user_guide.html
  - label: RHEL system roles
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/automating_system_administration_by_using_rhel_system_roles/index
---

## Task

Work on `cp1` in `/home/student/rhce/role-roles-02`. The folder holds an `ansible.cfg` and an `inventory` with the group `plating` (both managed nodes). A role is waiting as a tarball: `/opt/rhce/role-roles-02/antimony-1.0.0.tar.gz`.

1. Write a file `requirements.yml` that installs the role from that tarball under the name `antimony`.
2. Install it from the requirements file into the directory `roles` of the project folder.
3. Write a playbook `plating.yml` that applies two roles to all hosts:
   - `antimony`, with its variable `antimony_message` set to `Antimony lab node`. The role writes that text to `/etc/motd.d/antimony`.
   - the RHEL system role for SELinux, installed on `cp1` under `/usr/share/ansible/roles`, set so that TCP port `8977` gets the SELinux type `http_cache_port_t`. Do not set the SELinux mode with it.
4. Run the playbook.

## Hints

### Hint 1

A role requirements file is a YAML list; each entry has `src` (where the role comes from: a Galaxy name, a URL, or a path to a tarball) and optionally `name` (what the role is called after installing). `ansible-galaxy role install --help` shows the options for the file and the target path.

### Hint 2

`ansible-galaxy role install -r requirements.yml -p roles`. After that, read `roles/antimony/defaults/main.yml` and `tasks/main.yml` to see what the role does and which variables it takes.

### Hint 3

The system roles are in `/usr/share/ansible/roles`, each with a `README.md` full of examples: `less /usr/share/ansible/roles/rhel-system-roles.selinux/README.md` and search for `selinux_ports`. That directory is on the default role search path, so `role: rhel-system-roles.selinux` works without installing anything.

## Checks

- requirements.yml names the tarball as the source of a role called antimony
- The role is installed in roles/antimony in the project folder
- plating.yml passes the syntax check
- /etc/motd.d/antimony on both nodes holds the line Antimony lab node
- TCP port 8977 has the SELinux type http_cache_port_t on both nodes

## Solution

`requirements.yml`:

```yaml
---
- src: /opt/rhce/role-roles-02/antimony-1.0.0.tar.gz
  name: antimony
```

```bash
cd ~/rhce/role-roles-02
ansible-galaxy role install -r requirements.yml -p roles
ansible-galaxy role list -p roles
less roles/antimony/defaults/main.yml
less /usr/share/ansible/roles/rhel-system-roles.selinux/README.md
```

`plating.yml`:

```yaml
---
- name: Message of the day and an SELinux port label
  hosts: all
  roles:
    - role: antimony
      vars:
        antimony_message: Antimony lab node

    - role: rhel-system-roles.selinux
      vars:
        selinux_ports:
          - ports: "8977"
            proto: tcp
            setype: http_cache_port_t
            state: present
```

```bash
ansible-playbook --syntax-check plating.yml
ansible-playbook plating.yml
ssh w1 "sudo semanage port -l | grep 8977"
```

Why it works: `ansible-galaxy role install` unpacks a role from wherever `src` points; `-p roles` puts it in the project instead of `~/.ansible/roles`, and `name` decides the directory name and therefore the name used in the playbook. A requirements file makes the installation repeatable: on the exam you are told which roles to install and where. The system roles come with the package `rhel-system-roles`; a role is configured only through its documented variables. With just `selinux_ports` set, the SELinux role leaves the mode and the policy alone and adds the port label, the same result as `semanage port -a -t http_cache_port_t -p tcp 8977`.

Not verified on a real machine: that `ansible-galaxy role install` in ansible-core 2.16 accepts a plain local path to a `.tar.gz` as `src` (if it does not, write `src: file:///opt/rhce/role-roles-02/antimony-1.0.0.tar.gz`); the variable layout of `selinux_ports` in the installed version of `rhel-system-roles.selinux` (check its README); and that port 8977 carries no SELinux label in the stock policy of the RHEL 10 family.
