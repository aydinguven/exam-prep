#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The definition goes before the directory it points at: an enabled repository without its
# directory would make every dnf call on that host fail. createrepo_c is a prerequisite and stays.
for node in cp1 w1 w2; do
  on_node "$node" "
    rm -f /etc/yum.repos.d/plover.repo
    rm -rf /srv/plover-repo
    true
  " || true
done
rm -f "/home/$LAB_USER/rhce/exam-a/plover.yml"
exit 0
