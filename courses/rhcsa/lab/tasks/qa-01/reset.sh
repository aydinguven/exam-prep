#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Everything happens on w1. The address, prefix and gateway are never touched: only the host
# name, this task's line in /etc/hosts and this task's search domain. The search domain is
# taken out with "device reapply", which does not take the interface down.
RESTORE='
if [ "$(hostnamectl --static 2>/dev/null)" != w1 ]; then hostnamectl set-hostname w1; fi
if grep -Eq "elbe\.example|^[[:space:]]*192\.0\.2\.45[[:space:]]" /etc/hosts 2>/dev/null; then
  # Take out only the names of this task: they may have been added to a line that must stay.
  # A line is dropped when it is this task address or when nothing but an address is left.
  sed -E "s/[[:space:]]+[^[:space:]#]*elbe\.example//g" /etc/hosts | grep -Ev "^[[:space:]]*192\.0\.2\.45([[:space:]]|\$)|^[[:space:]]*[0-9a-fA-F.:]+[[:space:]]*\$" >/etc/hosts.qa-01-new
  cat /etc/hosts.qa-01-new >/etc/hosts
  rm -f /etc/hosts.qa-01-new
fi
for uuid in $(nmcli -g UUID connection show 2>/dev/null); do
  changed=0
  for fam in ipv4 ipv6; do
    if nmcli -g "$fam.dns-search" connection show "$uuid" 2>/dev/null | tr "," "\n" | tr -d " " | grep -qx elbe.example; then
      nmcli connection modify "$uuid" "-$fam.dns-search" elbe.example >/dev/null 2>&1 && changed=1
    fi
  done
  if [ "$changed" = 1 ]; then
    dev="$(nmcli -g GENERAL.DEVICES connection show "$uuid" 2>/dev/null | head -n 1)"
    if [ -n "$dev" ]; then nmcli device reapply "$dev" >/dev/null 2>&1; fi
  fi
done
rm -rf /root/rhcsa-backup/qa-01
true
'
on_node w1 "$RESTORE" >/dev/null 2>&1 || true
exit 0
