#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/auto-storage-03/reset.sh"

DIR="/home/$LAB_USER/rhce/auto-storage-03"
mkdir -p "$DIR/vars"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
cat >"$DIR/inventory" <<'EOF'
[partitioned]
w1

[untouched]
w2
EOF

# The second extra disk of w1: the second whole disk of 1 GB or more that does not hold the root
# file system. The name differs between hypervisors, so it goes into a variable file, together
# with the name its first partition will get (sdb1, vdb1, nvme0n2p1).
DISK="$(on_node w1 "$(declare -f spare_disk); spare_disk 2" || true)"
if [ -z "$DISK" ]; then
  echo "Found no second extra disk on w1. Does the VM have its two 10 GB disks?" >&2
  exit 1
fi
case "$DISK" in
  *[0-9]) PART="${DISK}p1" ;;
  *) PART="${DISK}1" ;;
esac

# The disk starts empty, and the partitioning module needs the parted command on the node.
on_node w1 "$(declare -f wipe_disk); wipe_disk $DISK"
on_node w1 "rpm -q parted >/dev/null 2>&1 || dnf -y -q install parted >/dev/null"

cat >"$DIR/vars/disk.yml" <<EOF
---
cardamom_disk: $DISK
cardamom_part: $PART
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"
echo "Ready. Work in $DIR. The disk to use on w1 is $DISK (see vars/disk.yml)."
