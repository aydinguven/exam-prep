#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/za-15/reset.sh"

DIR="/home/$LAB_USER/rhce/exam-a"
mkdir -p "$DIR"

# The first empty extra disk of w2: a whole disk that does not hold the root file system, has no
# partitions and carries no signature. The name differs between hypervisors, so it goes into a
# variable file.
DISK="$(on_node w2 'root=$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" 2>/dev/null | head -n 1); for d in $(lsblk -dn -o NAME,TYPE | awk "\$2 == \"disk\" { print \$1 }"); do [ "$d" = "$root" ] && continue; [ "$(lsblk -n -o NAME "/dev/$d" | wc -l)" = 1 ] || continue; [ -z "$(lsblk -dn -o FSTYPE "/dev/$d")" ] || continue; echo "/dev/$d"; break; done')"
if [ -z "$DISK" ]; then
  echo "Found no empty extra disk on w2. Does the VM have its two 10 GB disks?" >&2
  exit 1
fi
cat >"$DIR/petrel-disk.yml" <<EOF
---
petrel_disk: $DISK
EOF
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR" "$DIR/petrel-disk.yml"
echo "Ready. Work in $DIR. The disk to use on w2 is $DISK (see petrel-disk.yml)."
