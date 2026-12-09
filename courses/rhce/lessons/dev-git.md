---
id: dev-git
title: Clone, add, commit and push; working from VS Code
domain: source
competency: dev-git
order: 1
minutes: 20
---

## The idea

**Git** keeps the history of a folder. Every saved state is a **commit**. A **repository** is the folder plus that history, which lives in the hidden directory `.git`. Teams keep one copy on a server, the **remote**, and each person works in a **clone**, a full local copy that remembers where it came from under the name `origin`.

A changed file travels through three places:

1. the **working tree**: the files you edit
2. the **staging area**: what `git add` has marked for the next commit
3. the **history**: what `git commit` recorded, in your clone only

`git push` then sends your commits to the remote. Nothing reaches the server before that.

The exam objectives ask for two Git skills, cloning a repository and adding files to it, and for three things done from inside **Visual Studio Code**: create playbooks and push them, configure `ansible-navigator`, and run playbooks in an Ansible development container. This lab is a terminal on `cp1` and has no desktop, so **the VS Code part cannot be practised here**. It is described near the end of this lesson. The Git commands underneath are the same ones the editor runs for you, and those you can practise.

## Clone a repository

```bash
git clone https://git.example.com/team/playbooks.git          # into ./playbooks
git clone https://git.example.com/team/playbooks.git work     # into ./work
git clone /opt/rhce/dev-git-01/origin.git tungsten            # a path works as well
cd work
git remote -v                # where origin points
git status                   # branch, and what has changed
git log --oneline            # history, one line per commit
```

Git refuses to commit until it knows who you are. Set it once per user with `--global`, or inside a clone without it for that repository only:

```bash
git config --global user.name "Lab User"
git config --global user.email "lab-user@example.com"
git config --list
```

## Add files, commit and push

```bash
vim site.yml
git status                        # site.yml is "untracked"
git add site.yml                  # stage one file
git add .                         # or stage everything new and changed
git status                        # "Changes to be committed"
git commit -m "Add site playbook"
git push                          # send to origin
git log --oneline origin/main     # what the remote has now
```

A playbook committed this way:

```yaml
---
- name: Check every host
  hosts: all
  tasks:
    - name: Reach the host
      ansible.builtin.ping:
```

Useful around these steps:

```bash
git diff                     # changes not yet staged
git diff --staged            # changes staged for the commit
git restore --staged FILE    # unstage, keep the edit
git restore FILE             # throw the edit away
git pull                     # fetch and merge what others pushed
git push -u origin main      # first push of a new branch
```

If `git push` is rejected because the remote has commits you do not have, run `git pull` first, then push again.

Some files must never be committed: vault password files, `*.retry` files, navigator artifacts and logs. List them in a file named `.gitignore` in the repository, one pattern per line, and commit that file:

```text
vault-pass.txt
*-artifact-*.json
ansible-navigator.log
```

## Working from VS Code

Read this section as orientation. Menu names and extension details change between releases, so confirm them in [Red Hat's Ansible Automation Platform documentation](https://docs.redhat.com/en/documentation/red_hat_ansible_automation_platform) and in the exam instructions.

**Create playbooks and push them.** Open the folder of your clone in the editor. The **Ansible extension** published by Red Hat recognises playbooks and adds syntax highlighting, completion of module names and parameters, and checks as you type. The editor's **Source Control** view shows the same information as `git status`: changed and new files. There you stage a file (the equivalent of `git add`), type a message and commit, and then push or synchronise with the remote. The integrated terminal is always available, and every Git command from this lesson works there. If the buttons confuse you under time pressure, use the terminal.

**Configure ansible-navigator.** `ansible-navigator.yml` is an ordinary file in the project folder. You create and edit it in the editor like a playbook, with the keys from the lesson on configuring Ansible. The Ansible extension also has settings of its own, among them whether an execution environment is used and which image. Those settings affect what the extension does, not what `ansible-navigator` reads from its file.

**Run playbooks using an Ansible development container.** A development container is a container that the editor starts and then works inside: the terminal, the extensions and the tools all run in the container, while your project folder is mounted into it. The **Dev Containers** extension looks for the file `.devcontainer/devcontainer.json` in the project. It names the image and the extensions to install inside. A minimal file looks roughly like this:

```json
{
  "name": "ansible-dev",
  "image": "registry.example.com/ansible-dev-tools:latest",
  "customizations": {
    "vscode": {
      "extensions": ["redhat.ansible"]
    }
  }
}
```

The image name is a placeholder; the exam tells you which one to use. After the editor has reopened the folder in the container, you run a playbook from the integrated terminal with `ansible-navigator run` or `ansible-playbook`, or through the run commands that the Ansible extension adds for playbook files. Inside a development container the tools are already in the image, so `ansible-navigator` is normally used without a further execution environment.

## Exam traps

- `git commit` without `git add` commits nothing new. `git status` before and after every step.
- A commit is local. The task is only done after `git push`, and `git status` says "nothing to commit" and no longer "ahead of origin".
- Without `-m`, `git commit` opens an editor. Save and quit to finish the commit.
- `git clone` inside an existing clone creates a repository inside a repository. Check where you are with `pwd` first.
- `git add .` also stages secrets and artifacts. Write `.gitignore` before the first `git add .`.
- Encrypt a secrets file with Ansible Vault before you commit it. History keeps the clear text even after a later commit removes it.
- Git does not track empty directories.

## Find it on the system

- `git help clone`, `git help add`, `git help commit`, `git help push` (the manual pages, for example `man git-clone`)
- `git help -g` lists the guides; `man gittutorial` is a short walk through the basics
- `git status` itself: its output names the next command in most situations
- `ansible-navigator settings --sample` for the settings file you edit in the editor

## Try it

On `cp1`, as `student`. A bare repository in your own folder plays the server.

```bash
mkdir ~/try-git && cd ~/try-git
git init --bare -b main origin.git
git clone origin.git work
cd work
git config user.name "Try User"
git config user.email "try-user@example.com"
printf -- '- name: Try play\n  hosts: all\n  tasks:\n    - name: Reach the host\n      ansible.builtin.ping:\n' > try.yml
git status
git add try.yml
git commit -m "Add try playbook"
git push -u origin main
git log --oneline origin/main
git status
cd ~ && rm -rf ~/try-git
```

The warning about cloning an empty repository is expected. Then do the task for this topic.
