---
id: play-modules
title: Common modules and playbooks that reach a stated state
domain: plays
competency: play-modules
order: 1
minutes: 25
---

## The idea

An exam task reads like this: "On the hosts in group `web`, package X is installed, service Y runs and starts at boot, file Z has this content." That is a **state**, and your answer is a playbook that reaches it from any starting point.

Each sentence of the task becomes one task in the play, and each task is one module with a `state`. The skill is knowing which module handles which kind of thing and finding its parameters fast. You do not need to know the parameters by heart: `ansible-doc <module>` has them, with examples at the end.

A play has a fixed skeleton:

```yaml
---
- name: What this play is for
  hosts: web
  become: true
  vars:
    doc_root: /var/www/html
  tasks:
    - name: A sentence that says what must be true
      ansible.builtin.file:
        path: "{{ doc_root }}"
        state: directory
        mode: "0755"
```

`name`, `hosts` and `tasks` appear in nearly every play. `become`, `vars`, `vars_files`, `gather_facts` and `handlers` are added when needed. A playbook may hold several plays, one after the other, each with its own `hosts`.

## The modules you will use most

| Module | Manages | Key parameters |
|---|---|---|
| `ansible.builtin.dnf` | packages | `name`, `state` (`present`, `absent`, `latest`) |
| `ansible.builtin.service` | services | `name`, `state` (`started`, `stopped`, `restarted`, `reloaded`), `enabled` |
| `ansible.builtin.copy` | files with fixed content | `src` or `content`, `dest`, `owner`, `group`, `mode` |
| `ansible.builtin.template` | files with variables | `src`, `dest`, `owner`, `group`, `mode` |
| `ansible.builtin.file` | directories, links, permissions, deletion | `path`, `state` (`directory`, `touch`, `link`, `absent`), `mode` |
| `ansible.builtin.lineinfile` | one line in a file | `path`, `regexp`, `line`, `state` |
| `ansible.builtin.user`, `ansible.builtin.group` | accounts | `name`, `uid`, `groups`, `append`, `state` |
| `ansible.builtin.get_url` | downloads | `url`, `dest`, `mode` |
| `ansible.builtin.command`, `ansible.builtin.shell` | anything without a module | the command, `creates`, `removes` |
| `ansible.builtin.debug` | output while you work | `msg` or `var` |
| `ansible.builtin.stat` | facts about a file | `path` |
| `ansible.posix.firewalld` | firewall rules | `service` or `port`, `state`, `permanent`, `immediate` |

`state` means something different per module (`present` for a package, `started` for a service, `directory` for a file, `enabled` for a firewall rule). The documentation page lists the allowed values under the parameter.

## A playbook with two plays

```yaml
---
- name: Web servers
  hosts: web
  tasks:
    - name: Install the web server
      ansible.builtin.dnf:
        name:
          - httpd
          - mod_ssl
        state: present

    - name: Publish the start page
      ansible.builtin.copy:
        content: "Welcome to {{ inventory_hostname }}\n"
        dest: /var/www/html/index.html
        owner: root
        group: root
        mode: "0644"

    - name: Listen on all addresses
      ansible.builtin.lineinfile:
        path: /etc/httpd/conf/httpd.conf
        regexp: "^Listen "
        line: Listen 80

    - name: Start the web server now and at boot
      ansible.builtin.service:
        name: httpd
        state: started
        enabled: true

    - name: Open the firewall
      ansible.posix.firewalld:
        service: http
        state: enabled
        permanent: true
        immediate: true

- name: Database servers
  hosts: db
  tasks:
    - name: Create the group
      ansible.builtin.group:
        name: dbadmins
        state: present

    - name: Create the user
      ansible.builtin.user:
        name: dbops
        groups: dbadmins
        append: true
        state: present

    - name: Create a data directory
      ansible.builtin.file:
        path: /srv/dbdata
        state: directory
        owner: dbops
        group: dbadmins
        mode: "0750"
```

Why it works: the order follows the dependencies. The package must exist before its configuration file can be edited and its service started; the group must exist before the user joins it, and the user before it owns a directory. `dnf` takes a list, which is faster than a loop. `lineinfile` replaces the line that matches `regexp`, or adds `line` if nothing matches, so the result is the same on every run. `groups` with `append: true` adds the user to a group and keeps the other memberships; without `append` the user is removed from all groups not listed.

## When there is no module

`ansible.builtin.command` runs a program directly. `ansible.builtin.shell` runs it through a shell, which allows pipes, redirection and `&&`. Both report `changed` every time, because Ansible cannot know what the command did. Make them idempotent yourself:

```yaml
---
- name: Commands that behave
  hosts: all
  tasks:
    - name: Create a marker only once
      ansible.builtin.command:
        cmd: touch /var/tmp/lab-initialised
        creates: /var/tmp/lab-initialised

    - name: Read something without changing anything
      ansible.builtin.command: getenforce
      register: mode
      changed_when: false

    - name: Show it
      ansible.builtin.debug:
        var: mode.stdout
```

`creates` skips the task when the file is already there. `changed_when: false` tells Ansible that a read-only command never changes anything. Before reaching for `command`, search once: `ansible-doc -l | grep -i <keyword>`.

## Work in small steps

```bash
ansible-playbook --syntax-check site.yml
ansible-playbook -C --diff site.yml     # what would change
ansible-playbook site.yml
ansible-playbook site.yml               # second run: changed=0
ansible web -a "systemctl is-active httpd"
```

Write two or three tasks, run, fix, continue. A long playbook that was never run hides many errors behind the first one.

## Exam traps

- A second run that still reports `changed` loses points when the task says the playbook must be idempotent. Usual causes: `command` or `shell` without `creates` or `changed_when`, and `state: latest`.
- `state: restarted` on a service restarts it on every run. Use `started` in tasks and `restarted` only in handlers.
- `ansible.posix.firewalld` with only `permanent: true` writes the configuration but the running firewall stays as it was. Add `immediate: true`.
- `lineinfile` without `regexp` adds a second line when the old one differs slightly.
- `mode: 644` without quotes and without the leading zero is read as a decimal number. Write `mode: "0644"`.
- Use the host group the task names. `hosts: all` when the task says "on the web servers" changes machines it should not.
- `ansible.builtin.copy` with `src` reads from the control node. For a file that is already on the managed node, add `remote_src: true`.

## Find it on the system

- `ansible-doc ansible.builtin.dnf` (then `/EXAMPLES`), and the same for every module in the table
- `ansible-doc -l | grep -i <keyword>` to find a module
- `ansible-doc -s <module>` for a compact list of parameters to paste into a playbook
- `ansible-doc -t keyword -l` for play and task keywords, if your version supports it

## Try it

On `cp1`, as `student`. The play only creates and removes files under `/tmp` on the nodes.

```bash
mkdir ~/try-modules && cd ~/try-modules
printf '[defaults]\ninventory = ./inventory\nhost_key_checking = False\n\n[privilege_escalation]\nbecome = True\n' > ansible.cfg
printf '[web]\nw1\n\n[db]\nw2\n' > inventory
cat > try.yml <<'EOF'
---
- name: Try common modules
  hosts: all
  tasks:
    - name: Create a directory
      ansible.builtin.file:
        path: /tmp/try-modules
        state: directory
        mode: "0755"

    - name: Write a file
      ansible.builtin.copy:
        content: "color=blue\n"
        dest: /tmp/try-modules/app.conf
        mode: "0644"

    - name: Change one line
      ansible.builtin.lineinfile:
        path: /tmp/try-modules/app.conf
        regexp: "^color="
        line: color=green
EOF
ansible-playbook --syntax-check try.yml
ansible-playbook --diff try.yml
ansible-playbook --diff try.yml
ansible all -a "cat /tmp/try-modules/app.conf"
ansible all -m ansible.builtin.file -a "path=/tmp/try-modules state=absent"
cd ~ && rm -rf ~/try-modules
```

The second run does not report `changed=0`: `copy` puts `color=blue` back and `lineinfile` changes it again. Two tasks that manage the same line fight each other. Notice it here, and avoid it in your answers. Then do the tasks for this topic.
