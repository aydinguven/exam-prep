#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/za-05/reset.sh"

DIR="/home/$LAB_USER/rhce/exam-a"
SRC="/opt/rhce/za-05"
mkdir -p "$DIR" "$SRC"
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR"
chown -R "$LAB_USER": "$SRC"

# The "remote": a bare repository with one commit, made as the lab user so that user can push.
as_user "git init -q --bare -b main $SRC/kestrel.git"
as_user "git init -q -b main $SRC/seed"
cat >"$SRC/seed/README.md" <<'EOF'
# Kestrel playbooks

Playbooks for the managed hosts live in this repository.
EOF
chown -R "$LAB_USER": "$SRC/seed"
as_user "cd $SRC/seed && git add README.md && git -c user.name='Lab Setup' -c user.email=setup@example.com commit -q -m 'Initial commit' && git push -q $SRC/kestrel.git main"
rm -rf "$SRC/seed"
echo "Ready. Work in $DIR. The repository to clone is $SRC/kestrel.git."
