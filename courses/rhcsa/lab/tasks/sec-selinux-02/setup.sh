#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/sec-selinux-02/reset.sh"

D=/opt/rhcsa/sec-selinux-02
B=/root/rhcsa-backup/sec-selinux-02
mkdir -p "$D" "$B"
chmod 700 /root/rhcsa-backup "$B"
chmod a+rx /opt/rhcsa
chown "$LAB_USER": "$D"
cp -p /etc/selinux/config "$B/config"

# The process the task asks about must be there.
rpm -q cronie >/dev/null 2>&1 || dnf -y install cronie >/dev/null
systemctl start crond >/dev/null 2>&1 || true
pgrep -x crond >/dev/null || { echo "crond is not running on cp1." >&2; exit 1; }

# Permissive, never disabled: now and in the file that is read at boot.
sed -i 's/^SELINUX=.*/SELINUX=permissive/' /etc/selinux/config
restorecon /etc/selinux/config 2>/dev/null || true
setenforce 0

echo "Ready. SELinux on cp1 is permissive, now and in its configuration file."
