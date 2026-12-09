---
id: za-08
title: Loop, registered result, condition and error handling in one playbook
domain: plays
competency: play-control
host: cp1
minutes: 20
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Conditionals
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_conditionals.html
  - label: Loops
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_loops.html
  - label: Blocks
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_blocks.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01.

The hosts of `test` and `prod` start out different. Each has a file `/etc/curlew-role` that contains either `primary` or `standby`. Some have a file `/opt/curlew/seed.conf`, others do not.

Write the playbook `curlew.yml` with one play for the hosts of `test` and `prod`. It decides from what it finds on the host, never from the name of a host or of a group:

1. The directories `/srv/curlew/inbox`, `/srv/curlew/outbox` and `/srv/curlew/archive` exist with mode `0750`, created by a single task that loops over the three names.
2. Only on a host whose `/etc/curlew-role` says `primary`, the file `/etc/curlew-primary` exists with the line `primary=<inventory name of the host>`.
3. `/etc/curlew.conf` is a copy of `/opt/curlew/seed.conf` from the same host. Where that copy fails, the play does not stop for the host: `/etc/curlew.conf` then holds the line `source=fallback`.
4. Whether step 3 worked or not, `/etc/curlew-done` holds the line `done`.

Steps 3 and 4 are one block with a `rescue` section and an `always` section, not ignored errors.

Run the playbook. It must end with `failed=0` for every host, and a second run must report `changed=0`.

## Hints

### Hint 1

Four language features, one per step: `loop`, `register` with `when`, `block` with `rescue`, and `always`. `ansible-doc -t keyword block` and `ansible-doc -t keyword register` explain the keywords without internet.

### Hint 2

A command that only reads, such as `cat /etc/curlew-role`, reports "changed" on every run unless you add `changed_when: false`. The text it printed is in `<registered name>.stdout`.

### Hint 3

Copying a file that is already on the managed host needs `remote_src: true`; where the source is missing the task fails, and that is what the `rescue:` section catches. `always:` sits at the same level as `block:` and `rescue:`.

## Checks

- curlew.yml passes the syntax check
- curlew.yml uses a loop, a registered result, a condition and a block with rescue and always
- curlew.yml names neither a host nor one of the groups in a condition
- The directories inbox, outbox and archive exist under /srv/curlew on w1 and w2 with mode 0750
- /etc/curlew-primary on w1 holds the line primary=w1 and w2 has no such file
- /etc/curlew.conf on w1 holds the line source=seed
- /etc/curlew.conf on w2 holds the line source=fallback
- /etc/curlew-done on w1 and w2 holds the line done

## Solution

`curlew.yml`:

```yaml
---
- name: Curlew hosts
  hosts: test,prod
  vars:
    curlew_dirs:
      - inbox
      - outbox
      - archive
  tasks:
    - name: Create the working directories
      ansible.builtin.file:
        path: "/srv/curlew/{{ item }}"
        state: directory
        mode: "0750"
      loop: "{{ curlew_dirs }}"

    - name: Read the role of the host
      ansible.builtin.command:
        cmd: cat /etc/curlew-role
      register: curlew_role
      changed_when: false

    - name: Mark the primary host
      ansible.builtin.copy:
        content: "primary={{ inventory_hostname }}\n"
        dest: /etc/curlew-primary
        mode: "0644"
      when: curlew_role.stdout == 'primary'

    - name: Configuration with a fallback
      block:
        - name: Take the seed file if the host has one
          ansible.builtin.copy:
            src: /opt/curlew/seed.conf
            dest: /etc/curlew.conf
            remote_src: true
            mode: "0644"
      rescue:
        - name: Write the fallback configuration
          ansible.builtin.copy:
            content: "source=fallback\n"
            dest: /etc/curlew.conf
            mode: "0644"
      always:
        - name: Leave the done marker
          ansible.builtin.copy:
            content: "done\n"
            dest: /etc/curlew-done
            mode: "0644"
```

```bash
cd ~/rhce/exam-a
ansible-playbook --syntax-check curlew.yml
ansible-playbook curlew.yml
ansible-playbook curlew.yml      # second run: changed=0, rescued=1 on the host without a seed file
ansible test,prod -a "cat /etc/curlew.conf"
```

Why it works: `loop` runs one task once per list element with the element in `item`. `register` stores what a task returned, per host, so `curlew_role.stdout` is `primary` on one host and `standby` on the other, and `when` is evaluated for each host separately. `changed_when: false` tells Ansible that reading a file changes nothing. A failed task normally ends the play for that host; inside a `block`, the failure hands control to `rescue`, and if the rescue tasks succeed the host counts as rescued, not failed. `always` runs in both cases. On the host without a seed file the copy fails on every run and the rescue task finds its file already in place, so the second run still shows `changed=0`. The red "fatal" line in the output for that host is expected; the recap line is what counts.

Not verified on a real machine: that `ansible.builtin.copy` with `remote_src: true` and a missing source fails with an ordinary task failure that `rescue` catches (it is expected to, with the message that the source was not found).
