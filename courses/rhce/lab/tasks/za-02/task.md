---
id: za-02
title: Automation account with key and sudo on test and prod
domain: configure
competency: cfg-nodes
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: ansible.posix.authorized_key module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/posix/authorized_key_module.html
  - label: ansible.builtin.user module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/user_module.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01.

1. Create an SSH key pair of type ed25519 without a passphrase in the project directory: `wren_key` and `wren_key.pub`.
2. Write the playbook `wren.yml`. It brings every host in the groups `test` and `prod`, and no other host, to this state:
   - the user `wren` exists, with the comment `Automation account`,
   - `wren` can log in over SSH with the key `wren_key`,
   - `wren` may run every command with `sudo` without a password, through the file `/etc/sudoers.d/wren` (owner `root`, mode `0440`). The playbook must not put a file with a syntax error in place.
3. Run the playbook.

Do not change the account `student` or its sudo rule.

## Hints

### Hint 1

`ssh-keygen` makes the key pair on the control node. Three tasks follow: the account, the public key in the account's `authorized_keys`, and a sudoers file. `ansible-doc -l | grep authorized` finds the module for the key.

### Hint 2

The key module wants the text of the public key, not a path. A lookup reads a file on the control node: `lookup('ansible.builtin.file', 'wren_key.pub')`. A play can name two groups: `hosts: test,prod`.

### Hint 3

Write the sudoers file with `ansible.builtin.copy` and `content: "wren ALL=(ALL) NOPASSWD: ALL\n"`, and add `validate: /usr/sbin/visudo -cf %s` so that a typing mistake cannot break `sudo` on the node.

## Checks

- wren.yml passes the syntax check
- The ed25519 key pair wren_key and wren_key.pub is in the project directory
- The user wren exists on w1 and w2 with the comment Automation account and not on cp1
- /etc/sudoers.d/wren on w1 and w2 is valid, belongs to root and has mode 0440
- wren logs in on w1 with the key and runs sudo without a password
- wren logs in on w2 with the key and runs sudo without a password

## Solution

```bash
cd ~/rhce/exam-a
ssh-keygen -t ed25519 -N "" -f wren_key
```

`wren.yml`:

```yaml
---
- name: Automation account on test and prod
  hosts: test,prod
  tasks:
    - name: Create the user
      ansible.builtin.user:
        name: wren
        comment: Automation account
        state: present

    - name: Install the public key
      ansible.posix.authorized_key:
        user: wren
        key: "{{ lookup('ansible.builtin.file', 'wren_key.pub') }}"
        state: present

    - name: Allow sudo without a password
      ansible.builtin.copy:
        content: "wren ALL=(ALL) NOPASSWD: ALL\n"
        dest: /etc/sudoers.d/wren
        owner: root
        group: root
        mode: "0440"
        validate: /usr/sbin/visudo -cf %s
```

```bash
ansible-playbook --syntax-check wren.yml
ansible-playbook wren.yml
ssh -i wren_key wren@w1 sudo -n id
ssh -i wren_key wren@w2 sudo -n id
```

Why it works: a managed node needs an account that Ansible can reach with a key and a way for that account to become `root` without a password. The playbook itself still connects as `student` (from `ansible.cfg`), which already has both, and uses that to prepare `wren`. A lookup runs on the control node, so it reads `wren_key.pub` next to the playbook and passes the text to the module, which writes `~wren/.ssh/authorized_keys` with the right owner and modes. `validate` runs `visudo -cf` on the new file before it is put in place. The pattern `test,prod` is the union of both groups, which leaves `cp1` out.
