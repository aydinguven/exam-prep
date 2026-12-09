#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/auto-system-04/reset.sh"

DIR="/home/$LAB_USER/rhce/auto-system-04"
mkdir -p "$DIR"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
# The memory limit is a host variable. The value for w2 is far above what the VM has, so that
# one host takes the "not enough memory" path.
cat >"$DIR/inventory" <<'EOF'
[dev]
w1 ginger_min_memory_mb=512

[prod]
w2 ginger_min_memory_mb=900000
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"

# Save what the playbook will change, then make the graphical target the default. No reboot
# happens in this task, so the default target only changes a symbolic link.
for node in w1 w2; do
  on_node "$node" '
    B=/root/rhce-backup/auto-system-04
    mkdir -p "$B"
    sysctl -n net.ipv4.tcp_keepalive_time >"$B/keepalive"
    systemctl get-default >"$B/target"
    systemctl set-default graphical.target >/dev/null 2>&1
  '
done
echo "Ready. Work in $DIR."
