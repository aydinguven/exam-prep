#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/dev-git-02/reset.sh"

DIR="/home/$LAB_USER/rhce/dev-git-02"
SRC="/opt/rhce/dev-git-02"
mkdir -p "$DIR" "$SRC"
chown -R "$LAB_USER": "/home/$LAB_USER/rhce" "$SRC"

# The "remote": a bare repository with the branches main and release, made as the lab user so
# that user can push. The branch release is one commit ahead of main.
ID="-c user.name='Lab Setup' -c user.email=setup@example.com"
as_user "git init -q --bare -b main $SRC/origin.git"
as_user "git init -q -b main $SRC/seed"
cat >"$SRC/seed/README.md" <<'EOF'
# Caraway playbooks

Playbooks for the lab nodes live in this repository.
EOF
cat >"$SRC/seed/RELEASE.md" <<'EOF'
# Release 1.0

Only tested playbooks go on the branch release.
EOF
chown "$LAB_USER": "$SRC/seed/README.md" "$SRC/seed/RELEASE.md"
as_user "cd $SRC/seed && git add README.md && git $ID commit -q -m 'Initial commit'"
as_user "cd $SRC/seed && git checkout -q -b release && git add RELEASE.md && git $ID commit -q -m 'Start release 1.0'"
as_user "cd $SRC/seed && git push -q $SRC/origin.git main release"
rm -rf "$SRC/seed"
echo "Ready. Work in $DIR. The repository to clone is $SRC/origin.git."
