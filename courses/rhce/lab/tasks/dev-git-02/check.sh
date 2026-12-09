#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

G="git --git-dir=/opt/rhce/dev-git-02/origin.git"
C="cd ~/rhce/dev-git-02/caraway"

check "The clone is in ~/rhce/dev-git-02/caraway and its origin is the bare repository" as_user "$C && git remote get-url origin | grep -q '/opt/rhce/dev-git-02/origin.git'"
check "The clone holds the remote branch release and not the remote branch main" as_user "$C && git show-ref --verify -q refs/remotes/origin/release && ! git show-ref --verify -q refs/remotes/origin/main && ! git show-ref --verify -q refs/heads/main"
check "The clone is on the branch feature-caraway" as_user "$C && [ \"\$(git symbolic-ref --short HEAD)\" = feature-caraway ]"
check "The bare repository has the branch feature-caraway, exactly one commit ahead of release" as_user "[ \"\$($G rev-list --count release..feature-caraway)\" = 1 ] && [ \"\$($G rev-list --count feature-caraway..release)\" = 0 ]"
check "That commit has the message Add caraway playbook and the author Lab User with the address lab-user@example.com" as_user "$G log -1 --format='%s|%an|%ae' feature-caraway | grep -qx 'Add caraway playbook|Lab User|lab-user@example.com'"
check "caraway.yml on the branch feature-caraway holds the play Caraway check with the ping task" as_user "$G show feature-caraway:caraway.yml | grep -q 'name: Caraway check' && $G show feature-caraway:caraway.yml | grep -q 'ansible.builtin.ping'"
check "The branches main and release in the bare repository have no caraway.yml" as_user "$G cat-file -e release:RELEASE.md && ! $G cat-file -e release:caraway.yml 2>/dev/null && ! $G cat-file -e main:caraway.yml 2>/dev/null"
check "The local branch feature-caraway has origin and the remote branch of the same name as its upstream" as_user "$C && [ \"\$(git config branch.feature-caraway.remote)\" = origin ] && [ \"\$(git config branch.feature-caraway.merge)\" = refs/heads/feature-caraway ]"
check "The working tree is clean and the clone has nothing left to push" as_user "$C && [ -z \"\$(git status --porcelain --untracked-files=no)\" ] && [ \"\$(git rev-parse HEAD)\" = \"\$($G rev-parse refs/heads/feature-caraway)\" ]"
check "caraway.yml in the clone passes the syntax check" as_user "$C && ansible-playbook --syntax-check caraway.yml"
