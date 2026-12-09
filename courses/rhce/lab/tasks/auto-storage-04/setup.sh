#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/auto-storage-04/reset.sh"

DIR="/home/$LAB_USER/rhce/auto-storage-04"
mkdir -p "$DIR"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
# cp1 is a managed host here too, without SSH: it is the host that has no volume group, and the
# playbook only prints a message for it.
cat >"$DIR/inventory" <<'EOF'
[stores]
w1
w2

[control]
cp1 ansible_connection=local
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"

# A volume group of a different size on each node, on a partition of its first extra disk:
# 1536 MiB on w1 (room for 1000 MiB), 600 MiB on w2 (room for 400 MiB only). The disk is emptied
# first. sfdisk does the partitioning because parted is not on every node.
MAKE_VG='
  d=$(spare_disk 1)
  [ -n "$d" ] || { echo "no extra disk" >&2; exit 1; }
  wipe_disk "$d"
  echo ",${size}M" | sfdisk -q --label gpt "$d" >/dev/null || exit 1
  partprobe "$d" 2>/dev/null
  udevadm settle
  p=$(lsblk -ln -o PATH "$d" | sed -n 2p)
  [ -b "$p" ] || { echo "no partition on $d" >&2; exit 1; }
  wipefs -a "$p" >/dev/null 2>&1
  pvcreate -ff -y -q "$p" >/dev/null && vgcreate -q vg_paprika "$p" >/dev/null
'
on_node w1 "$(declare -f spare_disk wipe_disk); size=1540; $MAKE_VG"
on_node w2 "$(declare -f spare_disk wipe_disk); size=604; $MAKE_VG"
echo "Ready. Work in $DIR."
