#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

G="git --git-dir=/opt/rhce/dev-git-01/origin.git"
C="cd ~/rhce/dev-git-01/tungsten"

check "The clone is in ~/rhce/dev-git-01/tungsten and its origin is the bare repository" as_user "$C && git remote get-url origin | grep -q '/opt/rhce/dev-git-01/origin.git'"
check "The bare repository has at least two commits" as_user "[ \"\$($G rev-list --count HEAD)\" -ge 2 ]"
check "The latest commit in the bare repository has the message Add tungsten playbook" as_user "$G log -1 --format=%s HEAD | grep -qx 'Add tungsten playbook'"
check "The latest commit was made by Lab User with the address lab-user@example.com" as_user "$G log -1 --format='%an %ae' HEAD | grep -qx 'Lab User lab-user@example.com'"
check "tungsten.yml in the bare repository holds the play Tungsten check with the ping task" as_user "$G show HEAD:tungsten.yml | grep -q 'name: Tungsten check' && $G show HEAD:tungsten.yml | grep -q 'ansible.builtin.ping'"
check "README.md from the first commit is still in the repository" as_user "$G cat-file -e HEAD:README.md"
check "tungsten.yml in the clone passes the syntax check" as_user "$C && ansible-playbook --syntax-check tungsten.yml"
check "The working tree is clean and the clone has nothing left to push" as_user "$C && [ -z \"\$(git status --porcelain --untracked-files=no)\" ] && [ \"\$(git rev-parse HEAD)\" = \"\$($G rev-parse HEAD)\" ]"
