---
id: cont-templates
title: Jinja2 templates for configuration files
domain: content
competency: cont-templates
order: 1
minutes: 25
---

## The idea

`ansible.builtin.copy` puts the same file on every host. A **template** is a file with gaps that Ansible fills in for each host before copying it: the host's own name, its address, a port from a variable, a list of all hosts in a group. The language of the gaps is **Jinja2**, the same one you already use between `{{ }}` in playbooks.

A template is a text file on the control node, by convention with the ending `.j2`, kept in a directory `templates/` next to the playbook (or inside a role). The module `ansible.builtin.template` renders it on the control node and writes the result to the managed node. A second run with the same variables produces the same text, so the task reports `ok`.

Three kinds of markers exist:

| Marker | Meaning |
|---|---|
| `{{ expression }}` | Print the value |
| `{% statement %}` | Logic: `if`, `for`, `set`. Prints nothing itself |
| `{# text #}` | Comment, not in the output |

## A first template

`templates/motd.j2`:

```jinja
{{ ansible_managed | comment }}
Welcome to {{ ansible_facts['fqdn'] }}
System:  {{ ansible_facts['distribution'] }} {{ ansible_facts['distribution_version'] }}
Memory:  {{ ansible_facts['memtotal_mb'] }} MiB
Address: {{ ansible_facts['default_ipv4']['address'] }}
Contact: {{ admin_mail | default('root@localhost') }}
```

The playbook:

```yaml
---
- name: Message of the day from a template
  hosts: all
  vars:
    admin_mail: ops@example.com
  tasks:
    - name: Deploy the message of the day
      ansible.builtin.template:
        src: motd.j2
        dest: /etc/motd
        owner: root
        group: root
        mode: "0644"
```

Every variable the play can see is available in the template: play variables, inventory variables, facts, registered results and the special variables `inventory_hostname`, `groups` and `hostvars`. `ansible_managed` is a ready-made string saying that the file is managed by Ansible; the filter `comment` puts a `#` in front of it. `default(...)` supplies a value when the variable is not defined, instead of an error.

## Conditions and loops

`templates/app.conf.j2`:

```jinja
# Application settings for {{ inventory_hostname }}
port = {{ app_port }}
{% if app_debug %}
log_level = debug
{% else %}
log_level = warning
{% endif %}
{% if 'db' in group_names %}
role = database
{% endif %}

{% for user in app_admins %}
admin = {{ user.name }} <{{ user.mail }}>
{% endfor %}
workers = {{ [ansible_facts['processor_vcpus'], 4] | min }}
allowed = {{ app_networks | join(',') }}
```

With these variables:

```yaml
---
app_port: 8080
app_debug: false
app_admins:
  - name: ada
    mail: ada@example.com
  - name: lin
    mail: lin@example.com
app_networks:
  - 192.168.1.0/24
  - 10.0.0.0/8
```

Ansible removes the line break after a `{% ... %}` tag, so the `if` and `for` lines leave no empty lines behind. Inside a `for` loop, `loop.index` counts from 1 and `loop.last` is true on the final round.

Filters transform a value: `upper`, `lower`, `default('x')`, `join(', ')`, `length`, `int`, `sort`, `unique`, `to_nice_yaml`. `ansible-doc -t filter -l` lists all of them.

## One line per host: a hosts file

A classic exam task: write a file with a line for every host in the inventory, in the form of `/etc/hosts`.

`templates/hosts.j2`:

```jinja
127.0.0.1 localhost localhost.localdomain
{% for host in groups['all'] %}
{{ hostvars[host]['ansible_facts']['default_ipv4']['address'] }} {{ hostvars[host]['ansible_facts']['fqdn'] }} {{ hostvars[host]['ansible_facts']['hostname'] }}
{% endfor %}
```

```yaml
---
- name: Gather facts from every host first
  hosts: all
  tasks: []

- name: Write the file on the web servers only
  hosts: web
  tasks:
    - name: Deploy the host list
      ansible.builtin.template:
        src: hosts.j2
        dest: /etc/myhosts
        mode: "0644"
```

Why two plays: `hostvars[host]['ansible_facts']` only holds facts for hosts that had them gathered in this run. If the play ran on `web` alone, the `db` hosts would have no facts and the template would fail with an "undefined variable" error. The first play has no tasks; its only purpose is the fact gathering that every play does by default. In this lab, write to a file of your own such as `/etc/myhosts`, never to `/etc/hosts`.

## Validate and protect the result

```yaml
---
- name: A template with safety checks
  hosts: web
  tasks:
    - name: Deploy a sudoers file, checked before it is used
      ansible.builtin.template:
        src: webadmins.sudoers.j2
        dest: /etc/sudoers.d/webadmins
        owner: root
        group: root
        mode: "0440"
        validate: /usr/sbin/visudo -cf %s
        backup: true

    - name: Deploy a virtual host and reload the web server when it changed
      ansible.builtin.template:
        src: vhost.conf.j2
        dest: /etc/httpd/conf.d/vhost.conf
        mode: "0644"
      notify: Reload httpd

  handlers:
    - name: Reload httpd
      ansible.builtin.service:
        name: httpd
        state: reloaded
```

`validate` runs a command on the rendered file before it replaces the old one; `%s` stands for the temporary file. If the command fails, the old file stays. `backup: true` keeps a dated copy of the previous version. A template task is the typical place for `notify`: the service is reloaded only when the file really changed.

To see what a template would produce without writing it, run the playbook with `--check --diff`.

## Exam traps

- A template is a file of its own, not text inside the playbook. The playbook only names it in `src`.
- `src: motd.j2` is looked up in `templates/` next to the playbook. A template in the wrong directory gives "Could not find or access".
- `{% if %}` needs `{% endif %}` and `{% for %}` needs `{% endfor %}`. A missing end tag is reported with a line number of the template.
- Inside `{% %}` and inside `{{ }}`, variables are written bare: `{% if app_debug %}`, not `{% if {{ app_debug }} %}`.
- A fact is undefined when `gather_facts: false` is set, and `hostvars[other]` has no facts for a host outside the play.
- A string such as `"false"` from an INI inventory is true in an `if`, because it is a non-empty string. Use `| bool`.
- `copy` does not render templates. A file with `{{ }}` deployed by `copy` arrives with the braces in it.
- If the task demands an exact output format, compare the result on the node character by character: spaces and empty lines count.

## Find it on the system

- `ansible-doc ansible.builtin.template` (parameters, `validate`, the list of special template variables)
- `ansible-doc -t filter -l`, `ansible-doc -t filter ansible.builtin.default`, `ansible-doc -t test -l`
- `ansible <host> -m ansible.builtin.setup` to see the facts and their exact names
- `ansible <host> -m ansible.builtin.debug -a "var=hostvars[inventory_hostname]"` to see every variable of a host

## Try it

On `cp1`, as `student`. One file in `/tmp` on each node is written and removed.

```bash
mkdir -p ~/try-templates/templates && cd ~/try-templates
cat > templates/info.j2 <<'EOF'
{{ ansible_managed | comment }}
host = {{ inventory_hostname }}
os = {{ ansible_facts['distribution'] }} {{ ansible_facts['distribution_major_version'] }}
{% for h in groups['all'] %}
peer{{ loop.index }} = {{ h }}{% if h == inventory_hostname %} (me){% endif %}

{% endfor %}
EOF
cat > try.yml <<'EOF'
---
- name: Try a template
  hosts: all
  tasks:
    - name: Render the file
      ansible.builtin.template:
        src: info.j2
        dest: /tmp/try-templates.txt
        mode: "0644"
EOF
ansible-playbook -i w1,w2 try.yml --check --diff
ansible-playbook -i w1,w2 try.yml
ansible -i w1,w2 all -a "cat /tmp/try-templates.txt"
ansible -i w1,w2 all -m ansible.builtin.file -a "path=/tmp/try-templates.txt state=absent"
cd ~ && rm -rf ~/try-templates
```

The empty line after the `peer` line in the template is there on purpose: a `{% endif %}` at the end of a line swallows the line break, and the empty line puts it back. Then do the task for this topic.
