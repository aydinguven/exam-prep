---
id: cont-templates-02
title: Generate a hosts file for the whole inventory from a template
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
  - label: Special variables (groups, hostvars)
    url: https://docs.ansible.com/ansible/latest/reference_appendices/special_variables.html
---

## Task

Work on `cp1` in `/home/student/rhce/cont-templates-02`. The folder holds an `ansible.cfg` and an `inventory` with the groups `dev`, `test` and `prod`, one host each. Do not change these files.

Create the template `templates/clove-hosts.j2` and the playbook `clove.yml`. The playbook installs the file `/etc/clove-hosts` (owner `root`, mode `0644`) on the hosts in `dev` and on no other host. The file has this content and nothing else:

```text
127.0.0.1 localhost localhost.localdomain
::1 localhost localhost.localdomain
<default IPv4 address> <fully qualified name> <short host name>
```

The third line is repeated for every host in the inventory, whatever its group, with the values from the facts of that host. Neither the template nor the playbook contains a host name or an address: a host added to the inventory gets its line on the next run.

Run the playbook.

## Hints

### Hint 1

The file is written on one host but describes all of them. Facts of another host are in `hostvars['<host>']['ansible_facts']`, and only if that host gathered facts during the same run. So every host has to take part in the play, even though only one gets the file.

### Hint 2

Loop over `groups['all']` in the template. The three facts are `default_ipv4` (a dictionary with the key `address`), `fqdn` and `hostname`. Look at them with `ansible w1 -m ansible.builtin.setup -a "filter=ansible_default_ipv4"`.

### Hint 3

One play with `hosts: all` gathers every host's facts. Put `when: inventory_hostname in groups['dev']` on the template task so that only the `dev` hosts get the file. Two plays work too: the first with `hosts: all` and no tasks, the second with `hosts: dev`.

## Checks

- clove.yml passes the syntax check and templates/clove-hosts.j2 exists
- Neither clove.yml nor the template contains the name of a lab host
- /etc/clove-hosts on the dev host starts with the two localhost lines
- The file has a line for w1 with its default IPv4 address, a full name and the short name
- The file has a line for w2 with its default IPv4 address, a full name and the short name
- The file has a line for cp1 with its default IPv4 address, a full name and the short name
- The file has exactly five lines and none of them is empty
- The file is owned by root and has mode 0644
- The hosts in test and prod have no /etc/clove-hosts

## Solution

`templates/clove-hosts.j2`:

```jinja
127.0.0.1 localhost localhost.localdomain
::1 localhost localhost.localdomain
{% for host in groups['all'] %}
{{ hostvars[host]['ansible_facts']['default_ipv4']['address'] }} {{ hostvars[host]['ansible_facts']['fqdn'] }} {{ hostvars[host]['ansible_facts']['hostname'] }}
{% endfor %}
```

`clove.yml`:

```yaml
---
- name: Hosts file for the whole inventory
  hosts: all
  tasks:
    - name: Install the generated hosts file on the dev hosts
      ansible.builtin.template:
        src: clove-hosts.j2
        dest: /etc/clove-hosts
        owner: root
        group: root
        mode: "0644"
      when: inventory_hostname in groups['dev']
```

```bash
cd ~/rhce/cont-templates-02
ansible-playbook --syntax-check clove.yml
ansible-playbook clove.yml
ansible dev -a "cat /etc/clove-hosts"
```

Why it works: `hosts: all` makes every host run the implicit "Gathering Facts" task, which fills `hostvars[<host>]['ansible_facts']` for all three. The template task is skipped everywhere except on the `dev` hosts, but the template rendered for `w1` can read the facts of the other two because they were gathered in the same run. With `hosts: dev` alone the loop would stop with an error about an undefined `ansible_facts` key for the first host that is not in `dev`. `groups['all']` is the whole inventory, so the loop needs no host names. The `{% for %}` and `{% endfor %}` lines leave no empty lines behind because Ansible drops the line break after a block tag. In this inventory `cp1` is a managed host too, with `ansible_connection=local`: Ansible runs the modules on the control node itself instead of going through SSH.

Not verified on a real machine: that the fact `fqdn` is a single word on the lab VMs (the check accepts any word in the second column), and that the address found with `ip -4 route get 8.8.8.8` on each machine equals its `default_ipv4.address` fact.
