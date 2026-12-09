#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/fs-nfs-02/reset.sh"

# Client side: the packages, and the automounter off so that turning it on is part of the task.
rpm -q nfs-utils >/dev/null 2>&1 || dnf -y install nfs-utils >/dev/null
rpm -q autofs >/dev/null 2>&1 || dnf -y install autofs >/dev/null
B=/root/rhcsa-backup/fs-nfs-02
mkdir -p "$B"
if systemctl is-enabled -q autofs 2>/dev/null; then touch "$B/autofs-was-enabled"; fi
if systemctl is-active -q autofs 2>/dev/null; then touch "$B/autofs-was-active"; fi
systemctl disable --now autofs >/dev/null 2>&1 || true

# Server side on w2: one read-write export.
on_node w2 "rpm -q nfs-utils >/dev/null 2>&1 || dnf -y install nfs-utils >/dev/null"
on_node w2 "mkdir -p /srv/nfs/alder /etc/exports.d && chmod 755 /srv/nfs /srv/nfs/alder && echo 'alder planting plan, kept on the file server w2' >/srv/nfs/alder/alder.txt && chmod 644 /srv/nfs/alder/alder.txt"
on_node w2 "echo '/srv/nfs/alder *(rw,sync)' >/etc/exports.d/fs-nfs-02.exports"
on_node w2 "systemctl enable --now nfs-server >/dev/null 2>&1 && exportfs -ra"
on_node w2 "for s in nfs rpc-bind mountd; do firewall-cmd -q --permanent --add-service=\$s; firewall-cmd -q --add-service=\$s; done"

echo "Ready. w2 exports /srv/nfs/alder; autofs on cp1 is stopped and disabled."
