#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/auto-storage-01/reset.sh"

DIR="/home/$LAB_USER/rhce/auto-storage-01"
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
[storage]
w1

[plain]
w2
EOF

# The first empty extra disk of w1: a whole disk that does not hold the root file system, has no
# partitions and carries no signature. The name differs between hypervisors, so it goes into a
# variable file.
DISK="$(on_node w1 'root=$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" 2>/dev/null | head -n 1); for d in $(lsblk -dn -o NAME,TYPE | awk "\$2 == \"disk\" { print \$1 }"); do [ "$d" = "$root" ] && continue; [ "$(lsblk -n -o NAME "/dev/$d" | wc -l)" = 1 ] || continue; [ -z "$(lsblk -dn -o FSTYPE "/dev/$d")" ] || continue; echo "/dev/$d"; break; done')"
if [ -z "$DISK" ]; then
  echo "Found no empty extra disk on w1. Does the VM have its two 10 GB disks?" >&2
  exit 1
fi
cat >"$DIR/vars/disk.yml" <<EOF
---
lab_disk: $DISK
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"
echo "Ready. Work in $DIR. The disk to use on w1 is $DISK (see vars/disk.yml)."
