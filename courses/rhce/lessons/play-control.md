---
id: play-control
title: Registered results, conditionals, loops and error handling
domain: plays
competency: play-control
order: 2
minutes: 30
---

## The idea

A plain list of tasks does the same thing on every host. Four tools make a play react to what it finds:

- **register** stores the result of a task in a variable, so later tasks can use it.
- **when** runs a task only if a condition is true.
- **loop** runs a task once per item of a list.
- **Error handling** decides what counts as a failure and what happens after one.

By default, a failed task ends the play for that host; the other hosts carry on. Everything in the error handling section changes that default in some way.

## Register a result and use it

```yaml
---
- name: Results, conditions and loops
  hosts: all
  tasks:
    - name: Ask which SELinux mode is active
      ansible.builtin.command: getenforce
      register: selinux_mode
      changed_when: false

    - name: Show the whole result once
      ansible.builtin.debug:
        var: selinux_mode

    - name: Show one field
      ansible.builtin.debug:
        msg: "SELinux is {{ selinux_mode.stdout }}"

    - name: Warn when it is not enforcing
      ansible.builtin.debug:
        msg: This host needs attention
      when: selinux_mode.stdout != "Enforcing"
```

A registered variable is a dictionary. For `command` and `shell` the useful keys are `stdout`, `stdout_lines` (a list), `stderr`, `rc` (the exit code), `changed` and `failed`. Other modules return other keys: print the variable with `debug` and `var:` once, or read the RETURN section of `ansible-doc <module>`.

## Conditionals

`when:` takes an expression without `{{ }}`. Variables are written bare, strings in quotes.

| Condition | True when |
|---|---|
| `ansible_facts['distribution'] == "AlmaLinux"` | the fact has this value |
| `ansible_facts['memtotal_mb'] < 2048` | number comparison |
| `inventory_hostname in groups['web']` | the host is in the group |
| `"web" in group_names` | the same, the other way round |
| `my_var is defined` | the variable exists |
| `result is failed`, `result is changed`, `result is skipped` | tests on a registered result |
| `"error" in result.stdout` | a string contains another |
| `a and b`, `a or b`, `not a` | combinations |

A list under `when:` means "all of these":

```yaml
---
- name: Conditions
  hosts: all
  tasks:
    - name: Install only on small Red Hat family hosts
      ansible.builtin.dnf:
        name: tar
        state: present
      when:
        - ansible_facts['os_family'] == "RedHat"
        - ansible_facts['memtotal_mb'] < 4096
```

A value that begins with a quote must be quoted as a whole for YAML: `when: "'web' in group_names"`.

## Loops

```yaml
---
- name: Loops
  hosts: all
  vars:
    lab_users:
      - name: ada
        shell: /bin/bash
      - name: lin
        shell: /sbin/nologin
  tasks:
    - name: Create several directories
      ansible.builtin.file:
        path: "/srv/{{ item }}"
        state: directory
        mode: "0755"
      loop:
        - reports
        - exports

    - name: Create users from a list of dictionaries
      ansible.builtin.user:
        name: "{{ item.name }}"
        shell: "{{ item.shell }}"
      loop: "{{ lab_users }}"
      when: item.shell != "/sbin/nologin"

    - name: Check several services
      ansible.builtin.command: "systemctl is-active {{ item }}"
      loop:
        - sshd
        - firewalld
      register: svc
      changed_when: false
      failed_when: false

    - name: Report each one
      ansible.builtin.debug:
        msg: "{{ item.item }} is {{ item.stdout }}"
      loop: "{{ svc.results }}"
```

With `loop`, `when` is checked for every item separately. A result registered in a loop has a list `results` with one entry per item, and each entry carries the original `item`. A dictionary is turned into a list with the filter `dict2items`; each element then has `key` and `value`.

## Error handling

| Keyword | Effect |
|---|---|
| `ignore_errors: true` | The task may fail; the play goes on. The result is still marked failed. |
| `failed_when: <condition>` | You define what failure is, for example by `rc` or text in `stdout`. |
| `changed_when: <condition>` | You define what a change is. `false` for read-only commands. |
| `block` / `rescue` / `always` | Group tasks. If one in `block` fails, `rescue` runs. `always` runs in both cases. |
| `force_handlers: true` (play) | Notified handlers run even if a later task fails. |
| `any_errors_fatal: true` (play) | One host failing stops the play for all hosts. |
| `ansible.builtin.fail`, `ansible.builtin.assert` | Stop on purpose, with a message. |

```yaml
---
- name: Error handling
  hosts: web
  force_handlers: true
  tasks:
    - name: Install and configure, with a fallback
      block:
        - name: Install the web server
          ansible.builtin.dnf:
            name: httpd
            state: present

        - name: Deploy the configuration
          ansible.builtin.copy:
            src: files/site.conf
            dest: /etc/httpd/conf.d/site.conf
            mode: "0644"
          notify: Restart httpd
      rescue:
        - name: Say what went wrong
          ansible.builtin.debug:
            msg: "Failed task: {{ ansible_failed_task.name }}"
      always:
        - name: Runs in both cases
          ansible.builtin.debug:
            msg: Block finished

    - name: Fail only on a real error
      ansible.builtin.command: grep -c lab-marker /etc/hosts
      register: marker
      changed_when: false
      failed_when: marker.rc > 1

    - name: Stop when a requirement is not met
      ansible.builtin.assert:
        that:
          - ansible_facts['memtotal_mb'] >= 512
        fail_msg: Not enough memory
        success_msg: Memory is fine

  handlers:
    - name: Restart httpd
      ansible.builtin.service:
        name: httpd
        state: restarted
```

Why it works: `grep` exits with 1 when it finds nothing, which is not an error here, so `failed_when` accepts 0 and 1. If a task in `block` fails and `rescue` finishes without error, the host counts as rescued and the play continues with the next task. `when`, `become` and similar keywords written on a block apply to every task inside it.

A **handler** is a task under `handlers:` that runs only when a task with `notify: <handler name>` reports `changed`. It runs once at the end of the play, however many tasks notified it. To run pending handlers earlier, add a task with `ansible.builtin.meta: flush_handlers`.

## Exam traps

- `register` inside a loop gives `var.results`, not `var.stdout`.
- A skipped task still registers a variable, but without `stdout`. Test `result is not skipped` or use `result.stdout | default('')`.
- `ignore_errors` does not cover unreachable hosts or syntax errors.
- `failed_when` and `changed_when` are evaluated after the task ran, so they may use the task's own registered result.
- `notify` must match the handler's `name` exactly, including capital letters. A wrong name is an error at run time.
- Handlers do not run if a later task fails, unless `force_handlers: true` is set or you pass `--force-handlers`.
- `rescue` only reacts to failures inside its own `block`.
- `loop` and `when` are task keywords: they line up with the module name, not with its parameters.

## Find it on the system

- `ansible-doc ansible.builtin.debug`, `ansible.builtin.assert`, `ansible.builtin.fail`, `ansible.builtin.meta`, `ansible.builtin.set_fact`
- The RETURN section at the end of each module page shows what `register` will hold
- `ansible-doc -t test -l` lists tests such as `failed`, `changed`, `defined`; `ansible-doc -t filter -l` lists filters
- `ansible-doc -t keyword block`, `ansible-doc -t keyword failed_when`, if your version supports the `keyword` type

## Try it

On `cp1`, as `student`. Nothing on the nodes is changed.

```bash
mkdir ~/try-control && cd ~/try-control
cat > try.yml <<'EOF'
---
- name: Try control structures
  hosts: all
  tasks:
    - name: Look for a line that is not there
      ansible.builtin.command: grep -c try-control-marker /etc/hosts
      register: marker
      changed_when: false
      failed_when: marker.rc > 1

    - name: Show the exit code
      ansible.builtin.debug:
        msg: "rc={{ marker.rc }} on {{ inventory_hostname }}"

    - name: Recover from a failure
      block:
        - name: This fails
          ansible.builtin.command: /usr/bin/false
          changed_when: false
      rescue:
        - name: Rescue ran
          ansible.builtin.debug:
            msg: "Recovered from {{ ansible_failed_task.name }}"

    - name: Loop with a condition
      ansible.builtin.debug:
        msg: "{{ item }} is even"
      loop: [1, 2, 3, 4]
      when: item % 2 == 0
EOF
ansible-playbook -i w1,w2 try.yml
cd ~ && rm -rf ~/try-control
```

Look at the recap: `rescued=1` and `failed=0` on both hosts. Then do the tasks for this topic.
