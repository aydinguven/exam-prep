#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# All three machines, in case the playbook was run against the wrong hosts. Only the daemon
# package goes, and only where it is installed; the rsync client itself belongs to the base
# system and stays.
for node in cp1 w1 w2; do
  on_node "$node" "
    rpm -q rsync-daemon >/dev/null 2>&1 && {
      systemctl disable --now rsyncd >/dev/null 2>&1
      dnf -y -q remove rsync-daemon >/dev/null 2>&1 || { sleep 20; dnf -y -q remove rsync-daemon >/dev/null 2>&1; }
    }
    rpm -q rsync-daemon >/dev/null 2>&1 || rm -f /etc/rsyncd.conf /etc/rsyncd.conf.rpmsave
    rm -rf /srv/magpie
    true
  " || true
done
# Only this task's role: other tasks of the exam keep their own roles in the same directory.
DIR="/home/$LAB_USER/rhce/exam-a"
rm -f "$DIR/magpie.yml"
rm -rf "$DIR/roles/magpie"
rmdir "$DIR/roles" 2>/dev/null
exit 0
