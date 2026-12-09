#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/za-06/reset.sh"

DIR="/home/$LAB_USER/rhce/exam-a"
mkdir -p "$DIR"
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR"

# A real, empty repository on every host, with valid metadata, so that the definition the
# playbook writes can never block dnf. dnf takes a lock, and other setups of the exam may hold
# it at this moment, so try twice. createrepo_c stays installed.
for node in cp1 w1 w2; do
  on_node "$node" "dnf -y -q install createrepo_c >/dev/null || { sleep 20; dnf -y -q install createrepo_c >/dev/null; }"
  on_node "$node" "mkdir -p /srv/plover-repo && createrepo_c -q /srv/plover-repo && chmod -R a+rX /srv/plover-repo"
done
echo "Ready. Work in $DIR. The repository directory on every host is /srv/plover-repo."
