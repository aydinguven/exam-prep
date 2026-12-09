---
id: control-node
title: Control node
---

This page ends with Ansible on `cp1`, two managed nodes that answer it, and the `rhce` command.

The current EX294 objectives no longer ask you to install a control node, so a script does it. Read what it does all the same: you are expected to know where Ansible's pieces live.

## 1. Copy the lab to cp1

In this app, open **Settings**, check the `cp1` target under **Lab connection** (for example `student@192.168.1.231`, or the RHCSA lab's `cp1` if you share it), and press **Sync lab to cp1**. This copies the course's lab folder to `~/rhce-lab` on `cp1` and installs the `rhce` command. The command line does the same:

```powershell
npm run sync-lab -- rhce student@IP_OF_CP1
```

## 2. Prepare the control node and the managed nodes

On `cp1` (the **Terminal** button in the sidebar opens a shell there):

```bash
sudo bash ~/rhce-lab/prepare-control-node.sh
```

| It installs | Where | Why |
|---|---|---|
| `ansible-core`, `git` | `cp1`, from AppStream | `ansible`, `ansible-playbook`, `ansible-doc`, `ansible-galaxy`, `ansible-vault` |
| `ansible-navigator` | `cp1`, from PyPI | the second way to run playbooks that the exam names |
| `rhel-system-roles` | `cp1`, under `/usr/share/ansible` | ready-made roles for time, SELinux, storage and more |
| Collections `ansible.posix`, `community.general` | `cp1`, `/usr/share/ansible/collections` | firewall, mounts, SELinux, LVM and archive modules |
| `firewalld`, LVM and SELinux tools | all three | what those modules drive on a managed node |

It also writes `~/.ansible-navigator.yml`. On the exam, `ansible-navigator` runs playbooks inside a container image that Red Hat provides. This lab has no such image, so the file turns that off and `ansible-navigator run` uses the Ansible installed on `cp1`. Everything else about the tool is the same.

The script needs internet access from the VMs and is safe to run again.

## 3. Check

```bash
sudo rhce doctor
```

Every line should say `OK`. Then try Ansible yourself:

```bash
ansible -i w1,w2 all -m ansible.builtin.ping
ansible -i w1,w2 all -b -m ansible.builtin.command -a id
```

The first answers `pong` from both nodes; the second shows `uid=0(root)`, which proves privilege escalation works. Take a snapshot named `clean-lab` in **Lab setup**.

## How tasks work

Every task gets its own project folder on `cp1`, `~/rhce/<task>`, created by **Set up** with an `ansible.cfg` and an `inventory` unless writing those is the task. You write the playbook there and run it yourself. **Check** then looks at the managed nodes, and **Reset** removes the folder and undoes the changes on the nodes.

| Button | Command |
|---|---|
| Set up | `sudo rhce setup <task>` |
| Check | `sudo rhce check <task>` |
| Reset | `sudo rhce reset <task>` |

Copy a playbook you want to keep out of the project folder before you press Reset.

The exam runs your playbooks against freshly installed machines. Get used to proving that yours work from nothing: press Reset, press Set up, put your playbook back and run it once.

## What this lab cannot show you

The objectives include Visual Studio Code: writing playbooks, pushing them to Git and running them in a development container from the editor. That needs a desktop and is covered in the lesson "Clone, add, commit and push; working from VS Code", without tasks.
