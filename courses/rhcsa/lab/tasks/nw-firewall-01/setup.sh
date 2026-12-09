#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/nw-firewall-01/reset.sh"

systemctl is-active -q firewalld || { echo "firewalld is not running on cp1." >&2; exit 1; }
echo "Ready. The default zone is $(firewall-cmd --get-default-zone)."
