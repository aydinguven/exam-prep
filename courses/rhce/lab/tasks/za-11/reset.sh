#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# All three machines, in case the playbook was run against the wrong hosts. The SELinux mode is
# never touched by this task, so there is no mode to restore.
for node in cp1 w1 w2; do
  on_node "$node" '
    semanage port -d -t http_port_t -p tcp 17085 >/dev/null 2>&1
    getsebool tftp_home_dir 2>/dev/null | grep -q "on$" && setsebool -P tftp_home_dir off >/dev/null 2>&1
    true
  ' || true
done
rm -f "/home/$LAB_USER/rhce/exam-a/tern.yml"
exit 0
