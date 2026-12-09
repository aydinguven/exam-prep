#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

G="git --git-dir=/opt/rhce/za-05/kestrel.git"
C="cd ~/rhce/exam-a/kestrel"

check "The clone is in kestrel in the project directory and its origin is the bare repository" as_user "$C && [ -d .git ] && git remote get-url origin | grep -q '/opt/rhce/za-05/kestrel.git'"
check "The bare repository has at least two commits on main" as_user "[ \"\$($G rev-list --count main)\" -ge 2 ]"
check "The latest commit in the bare repository has the message Add kestrel playbook" as_user "$G log -1 --format=%s main | grep -qx 'Add kestrel playbook'"
check "The latest commit was made by Kestrel Admin with the address kestrel-admin@example.com" as_user "$G log -1 --format='%an %ae' main | grep -qx 'Kestrel Admin kestrel-admin@example.com'"
check "kestrel.yml in the bare repository holds the play Kestrel check with the ping task" as_user "$G show main:kestrel.yml | grep -q 'name: Kestrel check' && $G show main:kestrel.yml | grep -Eq '(ansible\.builtin\.)?ping:'"
check ".gitignore in the bare repository holds the line *.retry" as_user "$G show main:.gitignore | grep -qxF '*.retry'"
check "README.md from the first commit is still in the repository" as_user "$G cat-file -e main:README.md"
check "kestrel/kestrel.yml passes the syntax check from the project directory" as_user "cd ~/rhce/exam-a && ansible-playbook --syntax-check kestrel/kestrel.yml"
check "The working tree is clean and the clone has nothing left to push" as_user "$C && [ -d .git ] && [ -z \"\$(git status --porcelain)\" ] && [ \"\$(git rev-parse HEAD)\" = \"\$($G rev-parse main)\" ]"
