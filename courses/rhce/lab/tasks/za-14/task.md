---
id: za-14
title: Templates for a host list and a file that differs by group
domain: content
competency: cont-templates
host: cp1
minutes: 15
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Templating with Jinja2
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_templating.html
  - label: Special variables
    url: https://docs.ansible.com/ansible/latest/reference_appendices/special_variables.html
  - label: ansible.builtin.template module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/template_module.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01.

Write the playbook `egret.yml` and the two templates `templates/egret-hosts.j2` and `templates/egret-env.j2` in the project directory.

1. From `templates/egret-hosts.j2`, the file `/etc/egret-hosts` is created on the hosts of `dev` only. It has one line for every host of the inventory and nothing else, built by a loop in the template from the facts of each host:

   ```text
   <default IPv4 address> <fully qualified host name> <short host name>
   ```

   The three fields are separated by single spaces. The playbook must work when the inventory gains hosts: no host name is written into the template.
2. From `templates/egret-env.j2`, the file `/etc/egret-env` is created on every host of the inventory. It holds exactly one line: `Development` on the hosts of `dev`, `Test` on the hosts of `test`, `Production` on the hosts of `prod`.

Run the playbook.

## Hints

### Hint 1

A template can read the facts of other hosts through `hostvars['<name>']`, but only of hosts whose facts were gathered in this run. So facts must be gathered from all hosts even though `/etc/egret-hosts` goes to `dev` alone: a play on `all` first, a play on `dev` after it.

### Hint 2

`groups['all']` is the list of all inventory names. In the template: `{% for host in groups['all'] %}` on its own line, the line with the three values, `{% endfor %}` on its own line. Lines that hold only such a statement leave no empty line in the result.

### Hint 3

The facts are `default_ipv4.address`, `fqdn` and `hostname` under `hostvars[host]['ansible_facts']`. For the second template: `{% if inventory_hostname in groups['dev'] %}`, `{% elif ... %}`, `{% endif %}`.

## Checks

- egret.yml passes the syntax check
- templates/egret-hosts.j2 has a loop and both templates name no host
- /etc/egret-hosts on cp1 has exactly three lines
- /etc/egret-hosts on cp1 has a line with the address, a fully qualified name and the short name of each of cp1, w1 and w2
- /etc/egret-hosts is on cp1 and neither on w1 nor on w2
- /etc/egret-env on cp1 holds the single line Development
- /etc/egret-env on w1 holds the single line Test
- /etc/egret-env on w2 holds the single line Production

## Solution

`templates/egret-hosts.j2`:

```jinja
{% for host in groups['all'] %}
{{ hostvars[host]['ansible_facts']['default_ipv4']['address'] }} {{ hostvars[host]['ansible_facts']['fqdn'] }} {{ hostvars[host]['ansible_facts']['hostname'] }}
{% endfor %}
```

`templates/egret-env.j2`:

```jinja
{% if inventory_hostname in groups['dev'] %}
Development
{% elif inventory_hostname in groups['test'] %}
Test
{% elif inventory_hostname in groups['prod'] %}
Production
{% endif %}
```

`egret.yml`:

```yaml
---
- name: Environment file on every host
  hosts: all
  tasks:
    - name: Write the environment name
      ansible.builtin.template:
        src: templates/egret-env.j2
        dest: /etc/egret-env
        owner: root
        group: root
        mode: "0644"

- name: Host list on the development hosts
  hosts: dev
  tasks:
    - name: Write the host list
      ansible.builtin.template:
        src: templates/egret-hosts.j2
        dest: /etc/egret-hosts
        owner: root
        group: root
        mode: "0644"
```

```bash
cd ~/rhce/exam-a
mkdir -p templates
ansible-playbook --syntax-check egret.yml
ansible-playbook egret.yml
ansible-playbook egret.yml      # second run: changed=0
cat /etc/egret-hosts
ansible all -a "cat /etc/egret-env"
```

Why it works: the first play runs on `all`, so its fact gathering fills `hostvars` for every host, and those facts stay available for the rest of the playbook run. The second play runs on `dev` only, and its template loops over `groups['all']` and reads each host's facts through `hostvars`. A play on `dev` alone would fail with an undefined variable for `w1` and `w2`, whose facts nobody gathered. The template module removes the line break after a `{% ... %}` statement, so the loop and the `if` leave no empty lines. `inventory_hostname` is the host the template is rendered for and `groups['dev']` the member list of a group, which makes the same template produce a different line per host. `cp1` is in `dev` and in `balancers`; only the three groups the task names are tested.

Not verified on a real machine: that `ansible_facts['default_ipv4']['address']` is the address `ip -4 route get 8.8.8.8` reports as source on each host, which is how the check finds the expected address.
