---
id: cont-templates-01
title: Build a configuration file per host from a template
domain: content
competency: cont-templates
host: cp1
minutes: 20
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Templating with Jinja2
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_templating.html
  - label: ansible.builtin.template module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/template_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/cont-templates-01`. The folder holds an `ansible.cfg`, an `inventory` with the groups `app` and `cache`, and a `group_vars` directory that defines `vanadium_env` for all hosts and `vanadium_workers` per group. Do not change these files.

Create a Jinja2 template `templates/vanadium.conf.j2` and a playbook `vanadium.yml` that installs it on every host as `/etc/vanadium.conf` (owner `root`, mode `0644`). The resulting file has these lines in this order, with no empty lines and no leading spaces:

```text
# Managed by Ansible
node=<name of this host in the inventory>
env=<value of vanadium_env>
workers=<value of vanadium_workers>
cpus=<number of virtual CPUs of this host, from its facts>
role=primary                 (on hosts in the group app)
role=replica                 (on all other hosts)
peer=<host> <its IPv4 address>   (one line for every host in the inventory, this one included)
```

A host gets only one of the two `role=` lines. The address in a `peer=` line is the default IPv4 address from the facts of that host. Neither the template nor the playbook may contain a host name or an address: adding a host to the inventory must add a `peer=` line everywhere on the next run.

Run the playbook.

## Hints

### Hint 1

A template is the target file with `{{ expression }}` where a value belongs, `{% if ... %}` / `{% else %}` / `{% endif %}` around lines that depend on a condition, and `{% for x in list %}` / `{% endfor %}` around lines that repeat. `ansible.builtin.template` takes `src` and `dest` and finds `src` in a `templates` directory next to the playbook.

### Hint 2

The inventory is available as variables: `groups['app']` is the list of hosts in a group, `groups['all']` is every host, `inventory_hostname` is the current host. `ansible w1 -m ansible.builtin.setup | less` shows the facts; look for `processor_vcpus` and `default_ipv4`.

### Hint 3

Facts of another host are reached through `hostvars[<host>]['ansible_facts'][...]`. They are only there if that host gathered facts in the same run, so the play must target all hosts. Put each `{% ... %}` tag on a line of its own, starting in the first column: Ansible removes the line break after such a tag, so the tags leave no empty lines.

## Checks

- vanadium.yml passes the syntax check and templates/vanadium.conf.j2 exists
- /etc/vanadium.conf on w1 has node=w1, env=staging, workers=4 and role=primary
- /etc/vanadium.conf on w2 has node=w2, env=staging, workers=2 and role=replica
- The cpus line matches the number of CPUs of each node
- Both files have exactly two peer lines, one for w1 and one for w2, each with an IPv4 address
- The first line is the comment Managed by Ansible and no line is empty or starts with a space

## Solution

`templates/vanadium.conf.j2`:

```jinja
# Managed by Ansible
node={{ inventory_hostname }}
env={{ vanadium_env }}
workers={{ vanadium_workers }}
cpus={{ ansible_facts['processor_vcpus'] }}
{% if inventory_hostname in groups['app'] %}
role=primary
{% else %}
role=replica
{% endif %}
{% for host in groups['all'] %}
peer={{ host }} {{ hostvars[host]['ansible_facts']['default_ipv4']['address'] }}
{% endfor %}
```

`vanadium.yml`:

```yaml
---
- name: Vanadium configuration
  hosts: all
  tasks:
    - name: Install the configuration file
      ansible.builtin.template:
        src: vanadium.conf.j2
        dest: /etc/vanadium.conf
        owner: root
        group: root
        mode: "0644"
```

```bash
cd ~/rhce/cont-templates-01
ansible-playbook --syntax-check vanadium.yml
ansible-playbook vanadium.yml
ssh w1 cat /etc/vanadium.conf
```

Why it works: the template is rendered on the control node once per host, with that host's variables, and the result is copied to the node. `vanadium_env` comes from `group_vars/all.yml`; `vanadium_workers` from the file named after the host's group, which is why `w1` and `w2` get different numbers from the same template. `groups` and `hostvars` describe the whole inventory, so the `for` loop can write a line about every host, and `hostvars[host]['ansible_facts']` holds the facts that host gathered at the start of this play. Ansible sets the Jinja2 option `trim_blocks`, which drops the newline after a `{% %}` tag; tags on their own lines therefore vanish without a trace.

Not verified on a real machine: that the fact `processor_vcpus` equals the output of `nproc --all` on the lab VMs (the check compares the two).
