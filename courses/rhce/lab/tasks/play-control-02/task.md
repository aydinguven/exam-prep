---
id: play-control-02
title: Keep a play going when a step fails
domain: plays
competency: play-control
host: cp1
minutes: 20
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Error handling in playbooks
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_error_handling.html
  - label: Blocks
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_blocks.html
---

## Task

Work on `cp1` in `/home/student/rhce/play-control-02`. The folder holds an `ansible.cfg` and an `inventory` with the group `mills` (both managed nodes). Every node has two commands:

- `/usr/local/bin/aluminium-clean` does its work and then always ends with exit code 3.
- `/usr/local/bin/aluminium-probe` always ends with exit code 0. When the node is unhealthy, its output contains the word `FATAL`.

Write a playbook `resilient.yml` for all hosts that:

1. runs `aluminium-clean` and carries on although the command reports an error,
2. runs `aluminium-probe`. The task counts as failed when the output contains `FATAL`, and it never reports "changed",
3. writes the line `status=ok` into `/etc/aluminium-status` on a node where the probe succeeded,
4. writes the line `status=degraded` into `/etc/aluminium-status` on a node where the probe failed,
5. in both cases writes the line `finished` into `/etc/aluminium-done`.

Run the playbook. It must finish on both nodes with `failed=0` in the play recap, and no host may drop out of the play.

## Hints

### Hint 1

Three tools: `ignore_errors: true` lets the play continue after a failed task. `failed_when:` replaces the rule "exit code not 0 means failed" with your own condition. A `block:` groups tasks; its `rescue:` tasks run only if a task in the block failed, its `always:` tasks run either way.

### Hint 2

Register the probe result and use it in the condition of the same task: `failed_when: "'FATAL' in probe.stdout"`. Put the probe and the `status=ok` task in the `block:`, so that the second is skipped when the first fails.

### Hint 3

The task that writes `status=degraded` goes under `rescue:`, the one that writes `finished` under `always:`. A host whose failure was rescued counts as `rescued=1` in the recap, not as failed, and stays in the play.

## Checks

- resilient.yml passes the syntax check
- aluminium-clean has run on both nodes
- /etc/aluminium-status on w1 holds the line status=ok
- /etc/aluminium-status on w2 holds the line status=degraded
- /etc/aluminium-done on both nodes holds the line finished

## Solution

`resilient.yml`:

```yaml
---
- name: Probe the mills and record the result
  hosts: all
  tasks:
    - name: Clean up (the command always ends with an error)
      ansible.builtin.command:
        cmd: /usr/local/bin/aluminium-clean
      ignore_errors: true

    - name: Probe and record
      block:
        - name: Run the probe
          ansible.builtin.command:
            cmd: /usr/local/bin/aluminium-probe
          register: probe
          changed_when: false
          failed_when: "'FATAL' in probe.stdout"

        - name: Record a healthy node
          ansible.builtin.copy:
            content: "status=ok\n"
            dest: /etc/aluminium-status
            mode: "0644"
      rescue:
        - name: Record a degraded node
          ansible.builtin.copy:
            content: "status=degraded\n"
            dest: /etc/aluminium-status
            mode: "0644"
      always:
        - name: Record that the run finished
          ansible.builtin.copy:
            content: "finished\n"
            dest: /etc/aluminium-done
            mode: "0644"
```

```bash
cd ~/rhce/play-control-02
ansible-playbook --syntax-check resilient.yml
ansible-playbook resilient.yml
```

The recap shows `ignored=1` for both hosts, and `rescued=1` for the host whose probe said `FATAL`.

Why it works: normally a failed task removes the host from the rest of the play. `ignore_errors: true` prints the error and continues, which fits a command whose exit code you cannot trust. `failed_when` goes the other way: the probe exits 0, so Ansible would call it a success, and the condition turns the word `FATAL` into a failure. Inside a `block`, that failure skips the remaining block tasks and starts `rescue`; because the rescue tasks succeed, the host is not marked failed. `always` runs after both paths. `changed_when: false` keeps a read-only command from showing up as a change.
