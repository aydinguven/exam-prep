---
id: cfg-nodes
title: SSH keys, privilege escalation and files on managed nodes
domain: configure
competency: cfg-nodes
order: 2
minutes: 25
---

## The idea

Ansible can manage a node when three things are true:

1. The control node can log in over SSH as some user, without typing a password.
2. That user can become `root` with `sudo`, without typing a password.
3. Python is installed on the node (it is, on RHEL).

On the exam the managed nodes may arrive with only a password login. Your first job is then to create a key pair, distribute the public key and set up `sudo`, so that every later playbook runs unattended. The same modules that prepare a node are the ones that **deploy files** to it, which is the third objective here.

In this lab the user `student` already has all of this. The lesson and the tasks therefore work with an additional user. Never change `student`, its key or its `sudo` rule: you would lock yourself out.

## Create and distribute SSH keys

By hand, exactly as in RHCSA:

```bash
ls ~/.ssh/*.pub                                      # is there a key already?
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N ""     # key pair without a passphrase
ssh-copy-id -i ~/.ssh/id_ed25519.pub devops@w1       # asks for the password once
ssh devops@w1 hostname                               # must not ask again
```

Skip `ssh-keygen` when a key exists, and never overwrite one: in this lab the existing key of `student` is what lets you reach the nodes.

With many nodes you let Ansible do the copying. The first run needs a password, so you add `-k` (`--ask-pass`, the SSH password) and `-K` (`--ask-become-pass`, the sudo password). Password logins need the package `sshpass` on the control node.

```yaml
---
- name: Prepare managed nodes for an automation user
  hosts: all
  become: true
  tasks:
    - name: Create the user
      ansible.builtin.user:
        name: devops
        state: present

    - name: Install the public key of the control node user
      ansible.posix.authorized_key:
        user: devops
        key: "{{ lookup('ansible.builtin.file', '/home/student/.ssh/id_ed25519.pub') }}"
        state: present

    - name: Allow sudo without a password
      ansible.builtin.copy:
        content: "devops ALL=(ALL) NOPASSWD: ALL\n"
        dest: /etc/sudoers.d/devops
        owner: root
        group: root
        mode: "0440"
        validate: /usr/sbin/visudo -cf %s
```

```bash
ansible-playbook prepare.yml -k -K        # first run: passwords
ansible all -u devops -m ansible.builtin.ping
```

Why it works: `lookup('ansible.builtin.file', ...)` reads a file **on the control node** and returns its content, here the public key. `ansible.posix.authorized_key` adds that line to `~devops/.ssh/authorized_keys` on the node and sets the permissions that `sshd` demands. Adjust the path to the key file you really have (`ls ~/.ssh/*.pub`).

A key pair for a user on a managed node can be created by `ansible.builtin.user` with `generate_ssh_key: true`. Check the related parameters with `ansible-doc ansible.builtin.user`.

## Configure privilege escalation

Two sides have to agree.

**On the managed node** the user needs a `sudo` rule. A file of its own under `/etc/sudoers.d/` is the clean way, as in the playbook above. `validate` runs `visudo -cf` on the new file before it is moved into place; `%s` stands for the temporary file. A broken sudoers file would block `sudo` for everyone, so never leave `validate` out. A rule for a group starts with a percent sign: `%wheel ALL=(ALL) NOPASSWD: ALL`.

**On the control node** Ansible has to be told to use it:

```ini
[defaults]
remote_user = devops

[privilege_escalation]
become = True
become_method = sudo
become_user = root
become_ask_pass = False
```

The same can be set per run (`-b`, `--become-user`, `-K`), per play or per task:

```yaml
---
- name: Mostly unprivileged
  hosts: all
  become: false
  tasks:
    - name: Who am I
      ansible.builtin.command: whoami
      changed_when: false

    - name: This one needs root
      ansible.builtin.dnf:
        name: tar
        state: present
      become: true
```

A keyword on a task beats the one on the play, a keyword in the playbook beats `-b` on the command line, and the configuration file is the default for everything else.

## Deploy files to managed nodes

| Module | Use it for |
|---|---|
| `ansible.builtin.copy` | A file from the control node (`src`) or literal text (`content`) |
| `ansible.builtin.template` | A file with variables filled in (see the templates lesson) |
| `ansible.builtin.file` | Directories, links, owner, mode, deleting (`state: absent`) |
| `ansible.builtin.lineinfile` | One line in an existing file |
| `ansible.builtin.fetch` | The other direction: a file from the node to the control node |

```yaml
---
- name: Deploy files
  hosts: all
  tasks:
    - name: Create a directory
      ansible.builtin.file:
        path: /opt/reports
        state: directory
        owner: root
        group: root
        mode: "0755"

    - name: Copy a file from the project folder
      ansible.builtin.copy:
        src: files/report.conf
        dest: /opt/reports/report.conf
        owner: root
        group: root
        mode: "0644"
        backup: true

    - name: Bring a file back to the control node
      ansible.builtin.fetch:
        src: /etc/os-release
        dest: fetched/
```

A relative `src` is searched in a directory `files/` next to the playbook, then next to the playbook itself. `copy` compares checksums, so an unchanged file reports `ok`. `fetch` stores the file under `fetched/<hostname>/etc/os-release`, one directory per host.

## Exam traps

- Always quote the mode: `mode: "0644"`. Without quotes YAML reads a number and the file gets strange permissions.
- `content:` writes exactly what you give it. Add `\n` at the end inside double quotes, or the file has no final newline.
- `src: dir` copies the directory itself, `src: dir/` copies only what is inside it.
- A sudoers file with a dot or a tilde in its name is ignored by `sudo`. Use a plain name.
- `-k` asks for the SSH password, `-K` for the sudo password. Mixing them up gives "Missing sudo password".
- "Permission denied (publickey)" is an SSH problem; "Missing sudo password" is a privilege escalation problem. Read which one you have before changing things.
- `remote_user` is the login user. `become_user` is the user you turn into. They are rarely the same.

## Find it on the system

- `ansible-doc ansible.posix.authorized_key`, `ansible-doc ansible.builtin.user`
- `ansible-doc ansible.builtin.copy`, `ansible-doc ansible.builtin.file`, `ansible-doc ansible.builtin.fetch`
- `ansible-doc -t lookup ansible.builtin.file`
- `ansible-doc -t become ansible.builtin.sudo` for every setting of privilege escalation
- `man sudoers`, `man ssh-keygen`, `man ssh-copy-id`

## Try it

On `cp1`, as `student`. This creates a throwaway key in its own folder and one file in `/tmp` on the nodes, then removes both.

```bash
mkdir ~/try-nodes && cd ~/try-nodes
ssh-keygen -t ed25519 -f ./id_try -N "" -C try-nodes
cat id_try.pub
ansible -i w1,w2 all -m ansible.builtin.command -a whoami
ansible -i w1,w2 all -b -m ansible.builtin.command -a whoami
ansible -i w1,w2 all -b -m ansible.builtin.copy -a "content='deployed by ansible' dest=/tmp/try-nodes.txt mode=0644"
ansible -i w1,w2 all -m ansible.builtin.command -a "cat /tmp/try-nodes.txt"
ansible -i w1,w2 all -m ansible.builtin.fetch -a "src=/tmp/try-nodes.txt dest=fetched/"
find fetched -type f
ansible -i w1,w2 all -b -m ansible.builtin.file -a "path=/tmp/try-nodes.txt state=absent"
cd ~ && rm -rf ~/try-nodes
```

Then do the tasks for this topic.
