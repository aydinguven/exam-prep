---
id: za-05
title: Clone a repository, add a playbook, commit and push
domain: source
competency: dev-git
host: cp1
minutes: 10
difficulty: 1
kind: build
snapshot: false
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01. A Git repository is waiting at `/opt/rhce/za-05/kestrel.git`. It holds a `README.md`.

1. Clone the repository into the subdirectory `kestrel` of the project directory.
2. In the clone, set the Git identity for this repository only: name `Kestrel Admin`, address `kestrel-admin@example.com`.
3. Add two files to the clone:
   - `kestrel.yml`: a playbook with one play named `Kestrel check` that runs the ping module on the hosts of `webservers`,
   - `.gitignore` with the single line `*.retry`.
4. Commit both files in one commit with the message `Add kestrel playbook`.
5. Push the commit to the branch `main` of the repository you cloned from.

## Hints

### Hint 1

The whole cycle is `git clone`, edit, `git add`, `git commit`, `git push`. `git status` tells you at every step what Git sees; `git help <command>` works without internet.

### Hint 2

`git config user.name "..."` and `git config user.email ...` without `--global`, run inside the clone, set the identity for that repository only. Without an identity `git commit` refuses to work.

### Hint 3

`git add kestrel.yml .gitignore`, then `git commit -m "Add kestrel playbook"`, then `git push origin main`. `git log --oneline origin/main` shows whether the commit arrived.

## Checks

- The clone is in kestrel in the project directory and its origin is the bare repository
- The bare repository has at least two commits on main
- The latest commit in the bare repository has the message Add kestrel playbook
- The latest commit was made by Kestrel Admin with the address kestrel-admin@example.com
- kestrel.yml in the bare repository holds the play Kestrel check with the ping task
- .gitignore in the bare repository holds the line *.retry
- README.md from the first commit is still in the repository
- kestrel/kestrel.yml passes the syntax check from the project directory
- The working tree is clean and the clone has nothing left to push

## Solution

```bash
cd ~/rhce/exam-a
git clone /opt/rhce/za-05/kestrel.git kestrel
cd kestrel
git config user.name "Kestrel Admin"
git config user.email kestrel-admin@example.com
```

`kestrel/kestrel.yml`:

```yaml
---
- name: Kestrel check
  hosts: webservers
  tasks:
    - name: Check that the host answers
      ansible.builtin.ping:
```

`kestrel/.gitignore`:

```text
*.retry
```

```bash
git status
git add kestrel.yml .gitignore
git commit -m "Add kestrel playbook"
git push origin main
git status
git log --oneline origin/main
cd ..
ansible-playbook --syntax-check kestrel/kestrel.yml
```

Why it works: `git clone` copies the repository and remembers where it came from under the name `origin`. New files are unknown to Git until `git add` puts them into the staging area; `git commit` then records exactly what is staged, with the identity from `git config`, and `git push` sends the new commit to `origin`. Until the push, the commit exists only in your clone, and work that is not pushed is not there for whoever looks at the repository. Ansible reads `ansible.cfg` from the current directory only, so the playbook in the clone is checked and run from the project directory, where the configuration and the inventory with `webservers` are. To repair the last commit before it is pushed, `git commit --amend` replaces it instead of adding another one.
