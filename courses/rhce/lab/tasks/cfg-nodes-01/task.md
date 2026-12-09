---
id: cfg-nodes-01
title: Prepare an automation user on the managed nodes
domain: configure
competency: cfg-nodes
host: cp1
minutes: 20
difficulty: 2
kind: build
snapshot: false
docs:
  - label: ansible.posix.authorized_key module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/posix/authorized_key_module.html
  - label: Understanding privilege escalation
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_privilege_escalation.html
---

## Task

Work on `cp1` in `/home/student/rhce/cfg-nodes-01`. The folder holds an `ansible.cfg` and an `inventory` with the group `managed` (both managed nodes).

1. On `cp1`, create a new SSH key pair without a passphrase in the project folder: private key `cobalt_key`, public key `cobalt_key.pub`.
2. Write a playbook `nodes.yml` that brings every managed node to this state:
   - The user `cobalt` exists.
   - `cobalt` accepts SSH logins with the key `cobalt_key`.
   - The file `/etc/sudoers.d/cobalt` gives `cobalt` every command through `sudo` without a password. It belongs to `root`, has the mode `0440`, and the playbook must refuse to install it when its syntax is wrong.
3. Run the playbook.

Afterwards this works from `cp1` for both nodes:

```bash
ssh -i ~/rhce/cfg-nodes-01/cobalt_key cobalt@w1 sudo -n true
```

Do not change the user `student` or its `sudo` rule. A sudoers file with a syntax error can stop `sudo` for everyone on that node, which is why the validation in step 2 matters.

## Hints

### Hint 1

`ssh-keygen -t ed25519 -N "" -f cobalt_key` creates both files. Three tasks are enough: one for the user, one for the key, one for the sudoers file.

### Hint 2

`ansible-doc -l | grep -i authorized` finds the module for public keys. It wants the key text, not a file name: read the public key on the control node with the `file` lookup.

### Hint 3

`ansible.builtin.copy` (and `template`, `lineinfile`) has a `validate` parameter: a command that gets the temporary file as `%s` and must succeed before the file is moved into place. For sudoers that command is `/usr/sbin/visudo -cf %s`. The line itself: `cobalt ALL=(ALL) NOPASSWD: ALL`.

## Checks

- nodes.yml passes the syntax check
- The key pair cobalt_key and cobalt_key.pub is in the project folder
- The user cobalt exists on both nodes
- /etc/sudoers.d/cobalt on both nodes is valid, belongs to root and has mode 0440
- cobalt logs in on w1 with the key and runs sudo without a password
- cobalt logs in on w2 with the key and runs sudo without a password

## Solution

```bash
cd ~/rhce/cfg-nodes-01
ssh-keygen -t ed25519 -N "" -f cobalt_key
```

`nodes.yml`:

```yaml
---
- name: Automation user on the managed nodes
  hosts: all
  tasks:
    - name: Create the user
      ansible.builtin.user:
        name: cobalt
        state: present

    - name: Install the public key
      ansible.posix.authorized_key:
        user: cobalt
        key: "{{ lookup('ansible.builtin.file', 'cobalt_key.pub') }}"
        state: present

    - name: Allow sudo without a password
      ansible.builtin.copy:
        content: "cobalt ALL=(ALL) NOPASSWD: ALL\n"
        dest: /etc/sudoers.d/cobalt
        owner: root
        group: root
        mode: "0440"
        validate: /usr/sbin/visudo -cf %s
```

```bash
ansible-playbook --syntax-check nodes.yml
ansible-playbook nodes.yml
ssh -i cobalt_key cobalt@w1 sudo -n true && echo fine
ssh -i cobalt_key cobalt@w2 sudo -n true && echo fine
```

Why it works: Ansible needs two things on a managed node: an account it can reach over SSH with a key, and a way to become `root` without typing a password. A lookup always runs on the control node, so `lookup('ansible.builtin.file', 'cobalt_key.pub')` reads the public key next to the playbook and hands its text to the module, which appends it to `~cobalt/.ssh/authorized_keys` on the node with the right owner and modes. `validate` runs `visudo -cf` on the new file before it replaces anything; a typo makes the task fail instead of breaking `sudo`. To use the new account in Ansible you would set `remote_user = cobalt` and `private_key_file = ./cobalt_key` in `ansible.cfg`.
