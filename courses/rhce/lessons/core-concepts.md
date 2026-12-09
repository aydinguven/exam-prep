---
id: core-concepts
title: Inventories, modules, variables, facts, plays and the documentation
domain: core
competency: core-concepts
order: 1
minutes: 25
---

## The idea

Ansible runs on one machine, the **control node** (`cp1` in this lab), and configures other machines, the **managed nodes** (`w1`, `w2`), over SSH. Nothing is installed on a managed node except Python, which RHEL already has. Ansible copies a small program to the node, runs it, reads the result and removes it.

You do not write steps such as "run `dnf install`". You describe an end state ("the package is present") and a **module** works out whether anything has to change. Run the same playbook twice and the second run changes nothing. That property is called **idempotence**, and the exam grades it: your playbooks are run against fresh machines and must bring them to the stated state.

| Word | Meaning |
|---|---|
| Inventory | The list of managed nodes, sorted into groups |
| Module | A program that manages one kind of thing: a package, a file, a service |
| Task | One call of one module with its parameters |
| Play | A list of tasks tied to a set of hosts |
| Playbook | A YAML file holding one or more plays |
| Variable | A named value you set: in the play, the inventory or a file |
| Fact | A variable Ansible discovers on the node: host name, addresses, disks |
| Handler | A task that runs only when another task reports a change |
| Role | A reusable folder of tasks, variables, files and templates |
| Collection | A package of modules and roles with a two-part name such as `ansible.posix` |
| Configuration file | `ansible.cfg`: where the inventory is, which user connects, whether to become root |

## An inventory and an ad hoc command

The simplest inventory is an INI file. A name in brackets starts a group.

```ini
[web]
w1

[db]
w2
```

Two groups always exist: `all` and `ungrouped`. An **ad hoc command** runs one module without a playbook. It is the quickest way to test a connection or look at something.

```bash
ansible all -i inventory -m ansible.builtin.ping          # pong = SSH and Python work
ansible web -i inventory -m ansible.builtin.command -a "uptime"
ansible db  -i inventory -b -m ansible.builtin.dnf -a "name=tar state=present"
```

`-m` names the module, `-a` gives its arguments, `-b` means "become root". The name `ansible.builtin.ping` is a **fully qualified collection name**: collection `ansible.builtin`, module `ping`. Always write names this way.

## A playbook with the core pieces

```yaml
---
- name: Show the core pieces
  hosts: web
  vars:
    tools:
      - tree
      - tar
  tasks:
    - name: Install each tool
      ansible.builtin.dnf:
        name: "{{ item }}"
        state: present
      loop: "{{ tools }}"

    - name: Write a note on Red Hat family systems only
      ansible.builtin.copy:
        content: "{{ ansible_facts['hostname'] }} runs {{ ansible_facts['distribution'] }}\n"
        dest: /etc/core-note
        mode: "0644"
      when: ansible_facts['os_family'] == "RedHat"
      notify: Report the change

    - name: Run a command that is allowed to fail
      ansible.builtin.command: /usr/bin/false
      changed_when: false
      ignore_errors: true

  handlers:
    - name: Report the change
      ansible.builtin.debug:
        msg: The note was written or changed
```

Read it from the top:

- A playbook is a YAML list. Each item that has `hosts:` is a **play**.
- `vars:` defines a **variable**. `"{{ tools }}"` puts its value in. The quotes are required whenever a value starts with `{{`.
- `loop:` repeats the task once per list item. The current item is called `item`.
- Before the first task Ansible runs "Gathering Facts". The **facts** land in the dictionary `ansible_facts`.
- `when:` is a **conditional**. It is already an expression, so it takes no `{{ }}`.
- `notify:` names a **handler**. Handlers run once, at the end of the play, and only if the notifying task changed something.
- A failed task stops the play for that host. `ignore_errors: true` lets the play continue. This is the simplest form of **handling task failure**; the lesson on conditionals and error handling has the rest.

Tasks run from top to bottom, on all hosts of the play in parallel, one task at a time. Each line of output is `ok` (nothing to do), `changed`, `skipped` or `failed`.

## Where variables come from

A variable can be set in many places. Three are enough for most tasks: `vars:` in the play, a file loaded with `vars_files:`, and the inventory (the directories `group_vars/<group>.yml` and `host_vars/<host>.yml` next to the inventory file). When the same name is set twice, the more specific place wins: a host variable beats a group variable, play variables beat inventory variables, and `-e name=value` on the command line beats everything.

Some variables are always there without you setting them: `inventory_hostname` (the name of the current host in the inventory), `groups` (all groups with their hosts), `group_names` (groups of the current host) and `hostvars` (the variables of every host).

## Use the documentation on the system

The exam has no internet. Everything you need is in `ansible-doc`.

```bash
ansible-doc -l                          # every module that is installed
ansible-doc -l ansible.posix            # modules of one collection
ansible-doc -l | grep -i firewall       # find a module by keyword
ansible-doc ansible.builtin.copy        # full page; EXAMPLES are near the end
ansible-doc -s ansible.builtin.copy     # short list of parameters only
ansible-doc -t lookup -l                # other plugin types: lookup, filter, ...
```

Inside a page, type `/EXAMPLES` to jump to working tasks that you can copy and adapt. Parameters marked with `=` are required, those with `-` are optional. `ansible-navigator doc ansible.builtin.copy -m stdout` shows the same page through the navigator.

## Exam traps

- YAML uses spaces, never tabs, and indentation carries meaning. Module parameters sit one level deeper than the module name.
- `"{{ var }}"` needs quotes when it starts the value. `when:` needs no braces at all.
- A fact is only there if facts were gathered. With `gather_facts: false`, `ansible_facts` is empty.
- A handler does not run when its task reports `ok`, and it runs at the end of the play, not right after the task.
- `hosts: web` with a group that is missing from the inventory does not fail: the play is skipped with a warning. Read the output.
- `ansible.builtin.command` does not understand pipes or redirection. `ansible.builtin.shell` does, but a real module is almost always the better answer.

## Find it on the system

- `ansible-doc <module>` and `ansible-doc -l`: modules and their examples.
- `ansible-doc -t keyword -l`: the keywords allowed in a play or task (`become`, `when`, `loop`, ...). If this option is missing in your version, `ansible-doc --help` lists the plugin types it knows.
- `ansible --version`: the version, the configuration file in use and the module search path.
- `ansible-config dump --only-changed`: every setting that differs from the default.
- `ansible-inventory --graph`: the inventory as Ansible reads it.

## Try it

On `cp1`, as `student`:

```bash
mkdir ~/try-core && cd ~/try-core
printf '[web]\nw1\n\n[db]\nw2\n' > inventory
ansible all -i inventory -m ansible.builtin.ping
ansible-inventory -i inventory --graph
ansible web -i inventory -m ansible.builtin.setup -a "filter=ansible_distribution*"
ansible db -i inventory -m ansible.builtin.debug -a "var=group_names"
ansible-doc -l | wc -l
ansible-doc -s ansible.builtin.dnf | head -n 20
cd ~ && rm -rf ~/try-core
```

Then do the tasks for this topic.
