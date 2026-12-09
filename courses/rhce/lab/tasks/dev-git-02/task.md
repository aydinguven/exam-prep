---
id: dev-git-02
title: Clone one branch, work on a feature branch and push it with tracking
domain: source
competency: dev-git
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Red Hat Enterprise Linux documentation
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10
---

## Task

Work on `cp1` in `/home/student/rhce/dev-git-02`. A Git repository with the branches `main` and `release` waits at `/opt/rhce/dev-git-02/origin.git`. Treat it as the remote server.

1. Clone only the branch `release` of the repository into the directory `caraway` inside the project folder. The clone must not contain the branch `main`.
2. In the clone, set the author for this repository to the name `Lab User` and the address `lab-user@example.com`.
3. Create the branch `feature-caraway` from `release` and switch to it.
4. On that branch, add the file `caraway.yml` with exactly this content and commit it with the message `Add caraway playbook`:

   ```yaml
   - name: Caraway check
     hosts: all
     tasks:
       - name: Reach every host
         ansible.builtin.ping:
   ```

5. Push the branch to the remote under the same name, and make the remote branch the upstream of your local branch. The branches `main` and `release` on the remote must not change.

## Hints

### Hint 1

`git clone --help` describes two options that belong together here: one names the branch to check out, the other stops Git from fetching the remaining branches. `git branch -a` in the clone shows what you got.

### Hint 2

`git switch -c <name>` creates a branch from where you are and switches to it (`git checkout -b <name>` is the older spelling). `git status` shows the current branch in its first line.

### Hint 3

A new local branch has no counterpart on the remote yet, so a plain `git push` refuses and prints the command it wants: `git push --set-upstream origin <name>`, or `-u` for short. That one command pushes and records the upstream.

## Checks

- The clone is in ~/rhce/dev-git-02/caraway and its origin is the bare repository
- The clone holds the remote branch release and not the remote branch main
- The clone is on the branch feature-caraway
- The bare repository has the branch feature-caraway, exactly one commit ahead of release
- That commit has the message Add caraway playbook and the author Lab User with the address lab-user@example.com
- caraway.yml on the branch feature-caraway holds the play Caraway check with the ping task
- The branches main and release in the bare repository have no caraway.yml
- The local branch feature-caraway has origin and the remote branch of the same name as its upstream
- The working tree is clean and the clone has nothing left to push
- caraway.yml in the clone passes the syntax check

## Solution

```bash
cd ~/rhce/dev-git-02
git clone --branch release --single-branch /opt/rhce/dev-git-02/origin.git caraway
cd caraway
git branch -a
git config user.name "Lab User"
git config user.email "lab-user@example.com"
git switch -c feature-caraway
vim caraway.yml
```

`caraway.yml`:

```yaml
- name: Caraway check
  hosts: all
  tasks:
    - name: Reach every host
      ansible.builtin.ping:
```

```bash
ansible-playbook --syntax-check caraway.yml
git add caraway.yml
git commit -m "Add caraway playbook"
git push -u origin feature-caraway
git config --get-regexp '^branch\.feature-caraway\.'
git ls-remote --heads origin
```

Why it works: `--branch release` makes the clone check out `release` instead of the remote's default branch, and `--single-branch` limits what is fetched to that one branch, so `main` never arrives. A branch is only a name for a commit: `git switch -c` adds the name `feature-caraway` at the commit of `release`, and the next commit moves only that name. `release` and `main` stay where they were, locally and on the remote, because nothing was pushed to them. `git push -u origin feature-caraway` creates the branch on the remote and writes two settings into `.git/config`, `branch.feature-caraway.remote` and `branch.feature-caraway.merge`: that pair is the upstream, and it is why later a plain `git push` or `git pull` on this branch knows where to go. `git ls-remote --heads origin` asks the remote itself and lists three branches. The syntax check prints a warning about an empty inventory, because the clone has no `ansible.cfg`; that is not an error.

Not verified on a real machine: that `git push -u` records the upstream in a `--single-branch` clone exactly as in a full clone. Such a clone fetches only `release`, so `git status` may say that the upstream of `feature-caraway` is gone until you widen the fetch rule with `git remote set-branches --add origin feature-caraway` and run `git fetch`. The checks read the two `branch.feature-caraway.*` settings and compare the commit with the remote directly, so they do not depend on that.
