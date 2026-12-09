#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# cronie is a prerequisite that the setup installs; it stays. cp1 is included for the directory
# only, in case the playbook was run against the wrong hosts: the account never exists there.
for node in cp1 w1 w2; do
  on_node "$node" '
    crontab -r -u dunlin >/dev/null 2>&1
    rm -rf /srv/dunlin
    pkill -KILL -u dunlin >/dev/null 2>&1
    userdel -r dunlin >/dev/null 2>&1
    true
  ' || true
done
DIR="/home/$LAB_USER/rhce/exam-a"
rm -f "$DIR/dunlin.yml"
rm -rf "$DIR/dunlin-fetched"
exit 0
