#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/play-control-02/reset.sh"

DIR="/home/$LAB_USER/rhce/play-control-02"
mkdir -p "$DIR"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
cat >"$DIR/inventory" <<'EOF'
[mills]
w1
w2
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"

# Two small commands on every node:
#   aluminium-clean  does its work, then always exits 3
#   aluminium-probe  prints the content of /etc/aluminium-health and always exits 0
for node in w1 w2; do
  on_node "$node" '
    printf "%s\n" "#!/bin/bash" "mkdir -p /var/lib/aluminium" "touch /var/lib/aluminium/cleaned" "echo \"clean: 2 stale files left\" >&2" "exit 3" >/usr/local/bin/aluminium-clean
    printf "%s\n" "#!/bin/bash" "cat /etc/aluminium-health" "exit 0" >/usr/local/bin/aluminium-probe
    chmod 0755 /usr/local/bin/aluminium-clean /usr/local/bin/aluminium-probe
  '
done
# The probe is healthy on w1 and reports a fatal state on w2.
on_node w1 "echo 'probe: OK' >/etc/aluminium-health"
on_node w2 "echo 'probe: FATAL sensor offline' >/etc/aluminium-health"
echo "Ready. Work in $DIR."
