#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Put the saved time configuration back. Without a backup (setup never ran) only a server line
# for cp1 is taken out.
for node in w1 w2; do
  on_node "$node" '
    B=/root/rhce-backup/role-roles-03
    if [ -f "$B/chrony.conf" ]; then
      cat "$B/chrony.conf" >/etc/chrony.conf
      [ -f "$B/chronyd" ] && cat "$B/chronyd" >/etc/sysconfig/chronyd
      restorecon /etc/chrony.conf /etc/sysconfig/chronyd >/dev/null 2>&1
      systemctl try-restart chronyd >/dev/null 2>&1
    elif grep -Eqs "^[[:space:]]*server[[:space:]]+cp1([[:space:]]|\$)" /etc/chrony.conf; then
      sed -i -E "/^[[:space:]]*server[[:space:]]+cp1([[:space:]]|\$)/d" /etc/chrony.conf
      systemctl try-restart chronyd >/dev/null 2>&1
    fi
    rm -rf "$B"
    true
  ' || true
done
rm -rf "/home/$LAB_USER/rhce/role-roles-03"
exit 0
