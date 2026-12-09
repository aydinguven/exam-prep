#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then create the group and the two users the sudo rules are about, and
# remember what /etc/sudoers looks like so a check can tell that it was left alone.
bash "$LAB_DIR/tasks/usr-sudo-01/reset.sh"

E=/root/rhcsa-backup/usr-sudo-01
mkdir -p "$E"
chmod 700 /root/rhcsa-backup "$E"

groupadd andromeda
useradd -G andromeda spica
useradd regulus
sha256sum /etc/sudoers | cut -d' ' -f1 >"$E/sudoers.sha256"
echo "Ready. The group andromeda (member: spica) and the user regulus exist."
