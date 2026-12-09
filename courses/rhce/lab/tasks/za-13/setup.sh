#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/za-13/reset.sh"

DIR="/home/$LAB_USER/rhce/exam-a"
REF="/opt/rhce/za-13"
mkdir -p "$DIR" "$REF"
cat >"$DIR/lark-users.yml" <<'EOF'
---
lark_users:
  - name: robin
    uid: 3121
    job: developer
  - name: swift
    uid: 3122
    job: manager
  - name: ibis
    uid: 3123
    job: developer
  - name: stork
    uid: 3124
    job: manager
EOF
# A reference copy, so the check can tell whether the list was edited.
cp "$DIR/lark-users.yml" "$REF/lark-users.yml"
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR" "$DIR/lark-users.yml"
chown -R "$LAB_USER": "$REF"
echo "Ready. Work in $DIR. The list of accounts is lark-users.yml."
