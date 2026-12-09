---
id: core-concepts-01
title: Ad hoc commands, facts and the module documentation
domain: core
competency: core-concepts
host: cp1
minutes: 15
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Introduction to ad hoc commands
    url: https://docs.ansible.com/ansible/latest/command_guide/intro_adhoc.html
  - label: Discovering variables, facts and magic variables
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_vars_facts.html
---

## Task

Work on `cp1` in `/home/student/rhce/core-concepts-01`. The folder holds an `ansible.cfg` and an `inventory` with the group `smelters` (both managed nodes). Every managed node has a custom fact file, `/etc/ansible/facts.d/copper.fact`.

1. With one ad hoc command (no playbook), create the file `/etc/copper-adhoc` on every managed node. It contains the single line `made ad hoc` and has the mode `0600`.
2. Write a playbook `report.yml` that creates `/etc/copper-report.txt` on every managed node with exactly these four lines, each value taken from a fact or a variable of that host:

   ```text
   host=<name of the host in the inventory>
   family=<operating system family>
   kernel=<kernel release>
   line=<value of "line" in section "plant" of the custom fact copper>
   ```

   Run the playbook.
3. Use the documentation on the system to find the parameter of the module `ansible.builtin.lineinfile` that places a new line before the last line that matches a regular expression. Write the parameter name, and nothing else, into `answer.txt` in the project folder.

## Hints

### Hint 1

An ad hoc command has the form `ansible <pattern> -m <module> -a "<arguments>"`. To see all facts of one host, including the custom ones: `ansible w1 -m ansible.builtin.setup`, or only the custom ones with `-a "filter=ansible_local"`.

### Hint 2

Facts live in the dictionary `ansible_facts`. Custom facts from `/etc/ansible/facts.d/<name>.fact` appear under `ansible_facts['ansible_local']['<name>']`; an INI file gives one more level per section. The host name as written in the inventory is the magic variable `inventory_hostname`.

### Hint 3

`ansible.builtin.copy` with `content:` writes a file from a string, in an ad hoc command as well as in a playbook. `ansible-doc ansible.builtin.lineinfile` lists every parameter; search it with `/` for "before".

## Checks

- /etc/copper-adhoc on both nodes holds the line made ad hoc and has mode 0600
- report.yml passes the syntax check
- The report on w1 has host=w1, family=RedHat and line=smelter-1
- The report on w2 has host=w2, family=RedHat and line=smelter-2
- The kernel line of each report matches the running kernel of that node
- answer.txt names the lineinfile parameter insertbefore

## Solution

The ad hoc command:

```bash
cd ~/rhce/core-concepts-01
ansible all -m ansible.builtin.copy -a "content='made ad hoc' dest=/etc/copper-adhoc mode=0600"
```

Look at the facts before using them:

```bash
ansible w1 -m ansible.builtin.setup -a "filter=ansible_local"
ansible w1 -m ansible.builtin.setup -a "filter=ansible_kernel"
```

`report.yml`:

```yaml
---
- name: Fact report
  hosts: all
  tasks:
    - name: Write the report
      ansible.builtin.copy:
        dest: /etc/copper-report.txt
        mode: "0644"
        content: |
          host={{ inventory_hostname }}
          family={{ ansible_facts['os_family'] }}
          kernel={{ ansible_facts['kernel'] }}
          line={{ ansible_facts['ansible_local']['copper']['plant']['line'] }}
```

```bash
ansible-playbook --syntax-check report.yml
ansible-playbook report.yml
ansible-doc ansible.builtin.lineinfile     # search for "before"
echo insertbefore > answer.txt
```

Why it works: an ad hoc command runs one module once, with the same `ansible.cfg` and inventory as a playbook, so `become = True` applies and the file is written as root. Every play starts with the task "Gathering Facts", which runs the `setup` module and fills `ansible_facts` for each host. The same module reads every `*.fact` file under `/etc/ansible/facts.d`; the file name becomes the key under `ansible_local`, and for an INI file the section and the option are the next two keys. `ansible-doc` is on the exam machine, the internet is not.

Not verified on a real machine: that the ad hoc `content='made ad hoc'` argument is written without a trailing newline (the check accepts the line with or without one).
