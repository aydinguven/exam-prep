#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/dev-git-01/reset.sh"

DIR="/home/$LAB_USER/rhce/dev-git-01"
SRC="/opt/rhce/dev-git-01"
mkdir -p "$DIR" "$SRC"
chown -R "$LAB_USER": "/home/$LAB_USER/rhce" "$SRC"

# The "remote": a bare repository with one commit, made as the lab user so that user can push.
as_user "git init -q --bare -b main $SRC/origin.git"
as_user "git init -q -b main $SRC/seed"
cat >"$SRC/seed/README.md" <<'EOF'
# Tungsten playbooks

Playbooks for the lab nodes live in this repository.
EOF
chown "$LAB_USER": "$SRC/seed/README.md"
as_user "cd $SRC/seed && git add README.md && git -c user.name='Lab Setup' -c user.email=setup@example.com commit -q -m 'Initial commit' && git push -q $SRC/origin.git main"
rm -rf "$SRC/seed"
echo "Ready. Work in $DIR. The repository to clone is $SRC/origin.git."
