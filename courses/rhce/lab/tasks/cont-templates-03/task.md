---
id: cont-templates-03
title: One template, different content per inventory group
domain: content
competency: cont-templates
host: cp1
minutes: 15
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Templating with Jinja2
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_templating.html
  - label: ansible.builtin.template module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/template_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/cont-templates-03`. The folder holds an `ansible.cfg` and an `inventory` with the groups `dev`, `test` and `prod`, one host each. Do not change these files.

Create the template `templates/nutmeg-issue.j2` and the playbook `nutmeg.yml`. The playbook runs on all hosts and installs the file `/etc/nutmeg-issue` (owner `root`, mode `0644`) from that one template. The file consists of a single line:

- `Development` on hosts in the group `dev`
- `Test` on hosts in the group `test`
- `Production` on hosts in the group `prod`

Neither file contains a host name. Run the playbook.

## Hints

### Hint 1

A template can decide per host what to write: `{% if condition %}`, `{% elif condition %}`, `{% endif %}`. The template is rendered once for every host, with that host's variables.

### Hint 2

`groups['dev']` is the list of hosts in the group `dev`, and `inventory_hostname` is the host the template is being rendered for. The test is `inventory_hostname in groups['dev']`. The magic variable `group_names` (the groups of the current host) works as well: `'dev' in group_names`.

### Hint 3

Put every `{% ... %}` tag on a line of its own, starting in the first column. Ansible removes the line break after such a tag, so the result is exactly one line.

## Checks

- nutmeg.yml passes the syntax check
- templates/nutmeg-issue.j2 holds all three texts and no host name
- nutmeg.yml contains no host name
- /etc/nutmeg-issue on the dev host (cp1) is the single line Development
- /etc/nutmeg-issue on the test host (w1) is the single line Test
- /etc/nutmeg-issue on the prod host (w2) is the single line Production
- The file is owned by root and has mode 0644 on all three hosts

## Solution

`templates/nutmeg-issue.j2`:

```jinja
{% if inventory_hostname in groups['dev'] %}
Development
{% elif inventory_hostname in groups['test'] %}
Test
{% elif inventory_hostname in groups['prod'] %}
Production
{% endif %}
```

`nutmeg.yml`:

```yaml
---
- name: Issue text per environment
  hosts: all
  tasks:
    - name: Install the issue file
      ansible.builtin.template:
        src: nutmeg-issue.j2
        dest: /etc/nutmeg-issue
        owner: root
        group: root
        mode: "0644"
```

```bash
cd ~/rhce/cont-templates-03
ansible-inventory --graph
ansible-playbook --syntax-check nutmeg.yml
ansible-playbook nutmeg.yml
ansible all -a "cat /etc/nutmeg-issue"
```

Why it works: the play has one task for all hosts, and the difference between the hosts is inside the template. Ansible renders the template on the control node once per host; `inventory_hostname` is then the name of that host and `groups` is the same inventory-wide dictionary every time, so exactly one branch of the `if` is true. Only the text of that branch reaches the file. The alternative you often see, three `copy` tasks with a `when` each, gives the same files but triples the playbook; with a template a fourth environment is one more `elif`. The host in `dev` is `cp1` itself, declared with `ansible_connection=local`, so that play host is reached without SSH.
