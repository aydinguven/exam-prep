#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/run-boot-01/reset.sh"

# root on w1 gets a locked account without any password hash, in one step, so the account
# never has an empty password. The lab user and sudo are not touched.
on_node w1 "usermod -p '!!' root"
on_node w1 "passwd -S root | cut -d' ' -f2 | grep -Eqx 'L|LK'" || { echo "root on w1 is not locked after setup." >&2; exit 1; }

echo "Ready. root on w1 is locked and has no password. Take a snapshot of w1, then work on its console in the hypervisor."
