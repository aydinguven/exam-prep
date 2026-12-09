---
id: dev-git-01
title: Clone a repository, add a playbook, commit and push
domain: source
competency: dev-git
host: cp1
minutes: 10
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Red Hat Enterprise Linux documentation
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10
---

## Task

Work on `cp1` in `/home/student/rhce/dev-git-01`. A Git repository with one commit waits at `/opt/rhce/dev-git-01/origin.git`. Treat it as the remote server.

1. Clone the repository into the directory `tungsten` inside the project folder.
2. In the clone, set the author for this repository to the name `Lab User` and the address `lab-user@example.com`.
3. Add a file `tungsten.yml` to the clone with exactly this content:

   ```yaml
   - name: Tungsten check
     hosts: all
     tasks:
       - name: Reach every host
         ansible.builtin.ping:
   ```

4. Commit the file with the message `Add tungsten playbook`.
5. Push the commit to the repository you cloned from. The file `README.md` that was already there must stay.

## Hints

### Hint 1

The steps are always the same: `git clone <source> <directory>`, edit, `git status`, `git add <file>`, `git commit -m "<message>"`, `git push`. `git status` tells you at each point what Git sees.

### Hint 2

Git refuses to commit until it knows who you are. `git config user.name "..."` and `git config user.email "..."`, run inside the clone without `--global`, set that for this repository only.

### Hint 3

A clone remembers where it came from under the name `origin`, and its branch `main` already follows `origin/main`, so a plain `git push` is enough. `git log --oneline origin/main` shows what the remote has after the push.

## Checks

- The clone is in ~/rhce/dev-git-01/tungsten and its origin is the bare repository
- The bare repository has at least two commits
- The latest commit in the bare repository has the message Add tungsten playbook
- The latest commit was made by Lab User with the address lab-user@example.com
- tungsten.yml in the bare repository holds the play Tungsten check with the ping task
- README.md from the first commit is still in the repository
- tungsten.yml in the clone passes the syntax check
- The working tree is clean and the clone has nothing left to push

## Solution

```bash
cd ~/rhce/dev-git-01
git clone /opt/rhce/dev-git-01/origin.git tungsten
cd tungsten
git config user.name "Lab User"
git config user.email "lab-user@example.com"
vim tungsten.yml
```

`tungsten.yml`:

```yaml
- name: Tungsten check
  hosts: all
  tasks:
    - name: Reach every host
      ansible.builtin.ping:
```

```bash
ansible-playbook --syntax-check tungsten.yml
git status
git add tungsten.yml
git commit -m "Add tungsten playbook"
git push
git log --oneline origin/main
```

Why it works: a clone is a full copy of the repository with a link named `origin` back to its source. A new file is "untracked" until `git add` puts it in the staging area; `git commit` records what is staged, with your name, address and message, in your local copy only. `git push` sends the new commit to `origin`. The bare repository (a repository without working files, which is what a Git server keeps) then shows two commits, and `README.md` is untouched because you only added a file. The syntax check prints a warning about an empty inventory here, because the clone has no `ansible.cfg`; that is not an error.
