---
id: auto-system
title: Packages, repositories, services, firewall, users, scheduling and security
domain: automate
competency: auto-system
order: 1
minutes: 30
---

## The idea

This part of the exam is RHCSA again, written as playbooks. You know the commands: `dnf`, `systemctl`, `firewall-cmd`, `useradd`, `crontab`, `semanage`, `setsebool`. Each has a module that takes the same information as parameters and adds idempotence. The work is translating "what I would type" into "which module, which parameters".

| You would type | Module |
|---|---|
| `dnf install`, `dnf remove`, `dnf group install` | `ansible.builtin.dnf` |
| a file in `/etc/yum.repos.d/` | `ansible.builtin.yum_repository` |
| `rpm --import` | `ansible.builtin.rpm_key` |
| `systemctl enable --now` | `ansible.builtin.service` or `ansible.builtin.systemd_service` |
| `firewall-cmd --permanent --add-...` | `ansible.posix.firewalld` |
| `useradd`, `usermod`, `groupadd` | `ansible.builtin.user`, `ansible.builtin.group` |
| `crontab -e`, `at` | `ansible.builtin.cron`, `ansible.posix.at` |
| `setenforce` and `/etc/selinux/config` | `ansible.posix.selinux` |
| `setsebool -P` | `ansible.posix.seboolean` |
| `semanage fcontext -a` | `community.general.sefcontext` |

The parameter names below are the common ones. Before you rely on one you have not used, open `ansible-doc <module>` and look at its EXAMPLES.

## Repositories, packages and services

```yaml
---
- name: Repository, packages and services
  hosts: web
  tasks:
    - name: Import the signing key
      ansible.builtin.rpm_key:
        key: https://repo.example.com/RPM-GPG-KEY-example
        state: present

    - name: Define a repository
      ansible.builtin.yum_repository:
        name: example-apps
        description: Example applications
        baseurl: https://repo.example.com/apps/$basearch/
        gpgcheck: true
        gpgkey: https://repo.example.com/RPM-GPG-KEY-example
        enabled: true

    - name: Install packages and a package group
      ansible.builtin.dnf:
        name:
          - httpd
          - "@Development Tools"
        state: present

    - name: Remove a package
      ansible.builtin.dnf:
        name: telnet
        state: absent

    - name: Start a service now and at boot
      ansible.builtin.systemd_service:
        name: httpd
        state: started
        enabled: true
```

`yum_repository` writes `/etc/yum.repos.d/example-apps.repo`; `name` becomes the section name in brackets and `description` the `name=` line. A package group is written with a leading `@` and must be quoted, because `@` is special in YAML. `state: latest` with `name: "*"` updates everything. `ansible.builtin.service` works for the same service task; `systemd_service` adds `daemon_reload` and `masked`. `ansible.builtin.package_facts` and `ansible.builtin.service_facts` collect what is installed and running into `ansible_facts`, for use in `when:`.

## Firewall rules

```yaml
---
- name: Firewall rules
  hosts: web
  tasks:
    - name: Allow a service
      ansible.posix.firewalld:
        service: https
        state: enabled
        permanent: true
        immediate: true

    - name: Allow a port in a named zone
      ansible.posix.firewalld:
        port: 8443/tcp
        zone: public
        state: enabled
        permanent: true
        immediate: true

    - name: Take a service out again
      ansible.posix.firewalld:
        service: cockpit
        state: disabled
        permanent: true
        immediate: true
```

`permanent: true` is `--permanent`, `immediate: true` applies the rule to the running firewall as well. You nearly always want both. One task takes one thing; loop over a list for several ports. The module also accepts `rich_rule`, `source` and `interface`; see `ansible-doc ansible.posix.firewalld`.

## Users and groups

```yaml
---
- name: Users and groups
  hosts: all
  vars:
    ops_password: change-me-in-a-vault-file
  tasks:
    - name: Create a group with a fixed id
      ansible.builtin.group:
        name: opsteam
        gid: 3100
        state: present

    - name: Create a user
      ansible.builtin.user:
        name: opsanna
        uid: 3101
        groups: opsteam
        append: true
        shell: /bin/bash
        comment: Operations
        password: "{{ ops_password | password_hash('sha512') }}"
        update_password: on_create
        state: present

    - name: Remove a user and the home directory
      ansible.builtin.user:
        name: olduser
        state: absent
        remove: true
```

`group` is the primary group, `groups` the supplementary ones. `password` wants a hash, which the filter `password_hash('sha512')` produces. It salts differently on every run, so `update_password: on_create` keeps the task from reporting a change each time. Real passwords belong in a vault file, not in `vars:`.

## Scheduled tasks

```yaml
---
- name: Scheduling
  hosts: all
  tasks:
    - name: Run a job every five minutes on weekdays
      ansible.builtin.cron:
        name: log the load
        minute: "*/5"
        weekday: "1-5"
        user: root
        job: uptime >> /var/log/load.log

    - name: Remove a job
      ansible.builtin.cron:
        name: old cleanup
        user: root
        state: absent

    - name: Run a command once, in twenty minutes
      ansible.posix.at:
        command: touch /tmp/at-was-here
        count: 20
        units: minutes
        unique: true
```

`name` is how the module recognises its own entry: it is written as a comment above the line in the crontab. Change the name and you get a second entry. Fields you leave out are `*`. With `cron_file: <name>` the entry goes to `/etc/cron.d/<name>` instead of a user's crontab. `ansible.posix.at` needs the package `at` and the running service `atd` on the node.

## Security: SELinux

```yaml
---
- name: SELinux
  hosts: web
  tasks:
    - name: Keep SELinux enforcing
      ansible.posix.selinux:
        policy: targeted
        state: enforcing

    - name: Switch a boolean on, permanently
      ansible.posix.seboolean:
        name: httpd_can_network_connect
        state: true
        persistent: true

    - name: Add a file context rule
      community.general.sefcontext:
        target: "/srv/web(/.*)?"
        setype: httpd_sys_content_t
        state: present

    - name: Apply the rule to existing files
      ansible.builtin.command: restorecon -Rv /srv/web
      register: relabel
      changed_when: relabel.stdout | length > 0
```

`sefcontext` only records the rule, like `semanage fcontext -a`. Existing files keep their label until `restorecon` runs, which is why the last task exists. The SELinux modules need `python3-libselinux` and `policycoreutils-python-utils` on the managed node; in this lab they are installed.

Other security work uses modules you already know: `ansible.builtin.file` for owner, group and mode (including special bits such as `mode: "2775"`), `ansible.builtin.lineinfile` for settings in files like `/etc/login.defs`, and `ansible.posix.authorized_key` for SSH keys.

The **system roles** cover several of these areas with one variable block each: `rhel-system-roles.selinux`, `rhel-system-roles.firewall`, `rhel-system-roles.timesync`. Their `README.md` files under `/usr/share/ansible/roles/` list the variables.

## Exam traps

- `ansible.posix.firewalld` without `immediate: true` leaves the running firewall unchanged; without `permanent: true` the rule is gone after a reload.
- `groups:` without `append: true` removes the user from every group not listed.
- A clear-text string in `password:` creates an account nobody can log in to. It must be a hash.
- `minute: */5` without quotes is a YAML error, because `*` starts an alias. Quote cron fields that contain `*`.
- A cron task without `name` adds a new line on every run.
- `gpgcheck: true` without `gpgkey` (or an imported key) makes every install from that repository fail.
- `ansible.posix.selinux` can require a reboot when it changes between disabled and enabled. Do not switch SELinux off in a task.
- Enabling a service is not starting it: set both `enabled: true` and `state: started`.

## Find it on the system

- `ansible-doc ansible.builtin.dnf`, `ansible.builtin.yum_repository`, `ansible.builtin.rpm_key`
- `ansible-doc ansible.builtin.systemd_service`, `ansible.posix.firewalld`
- `ansible-doc ansible.builtin.user`, `ansible.builtin.group`, `ansible.builtin.cron`, `ansible.posix.at`
- `ansible-doc ansible.posix.selinux`, `ansible.posix.seboolean`, `community.general.sefcontext`
- `ansible-doc -t filter ansible.builtin.password_hash`
- `ls /usr/share/ansible/roles/`

## Try it

On `cp1`, as `student`. One cron entry is created and removed; the rest only reads.

```bash
ansible -i w1,w2 all -b -C -m ansible.builtin.dnf -a "name=tar state=present"
ansible -i w1,w2 all -b -m ansible.builtin.command -a "firewall-cmd --list-services"
ansible -i w1,w2 all -b -m ansible.builtin.command -a "getenforce"
ansible -i w1,w2 all -b -m ansible.builtin.cron -a "name=try-system minute=30 hour=3 user=root job=/usr/bin/true"
ansible -i w1,w2 all -b -m ansible.builtin.command -a "crontab -l -u root"
ansible -i w1,w2 all -b -m ansible.builtin.cron -a "name=try-system user=root state=absent"
ansible-doc ansible.posix.seboolean | sed -n '/EXAMPLES/,$p'
```

Then do the tasks for this topic.
