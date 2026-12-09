#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/core-concepts-02/reset.sh"

DIR="/home/$LAB_USER/rhce/core-concepts-02"
SRC="/opt/rhce/core-concepts-02"
mkdir -p "$DIR/host_vars" "$SRC"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
cat >"$DIR/inventory" <<'EOF'
[gardens]
w1
w2
EOF

# Device names differ between hypervisors and may differ between the two nodes, so each host
# gets its own variable file: the name of its first extra disk as the facts know it (without
# /dev/), and a name no machine has.
for node in w1 w2; do
  DISK="$(on_node "$node" "$(declare -f spare_disk); spare_disk 1" || true)"
  if [ -z "$DISK" ]; then
    echo "Found no extra disk on $node. Does the VM have its two 10 GB disks?" >&2
    exit 1
  fi
  cat >"$DIR/host_vars/$node.yml" <<EOF
---
fennel_disk_one: ${DISK#/dev/}
fennel_disk_two: sdzz
EOF
done

# The report with placeholders, to be deployed and filled in by the playbook.
cat >"$SRC/fennel-report.empty" <<'EOF'
# Hardware report
HOST=inventoryhostname
MEMORY_MB=memory_in_MB
BIOS=BIOS_version
DISK_ONE_SIZE=disk_one_size
DISK_TWO_SIZE=disk_two_size
PLOT=custom_fact
EOF
chmod 0644 "$SRC/fennel-report.empty"
chown -R "$LAB_USER": "/home/$LAB_USER/rhce" "$SRC"
echo "Ready. Work in $DIR. The empty report is $SRC/fennel-report.empty."
