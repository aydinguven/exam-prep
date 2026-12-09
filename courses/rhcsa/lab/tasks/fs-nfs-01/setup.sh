#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/fs-nfs-01/reset.sh"

# Client side: the mount helper.
rpm -q nfs-utils >/dev/null 2>&1 || dnf -y install nfs-utils >/dev/null

# Server side on w2: one read-only export.
on_node w2 "rpm -q nfs-utils >/dev/null 2>&1 || dnf -y install nfs-utils >/dev/null"
on_node w2 "mkdir -p /srv/nfs/larch /etc/exports.d && chmod 755 /srv/nfs /srv/nfs/larch && echo 'larch timber list, kept on the file server w2' >/srv/nfs/larch/larch.txt && chmod 644 /srv/nfs/larch/larch.txt"
on_node w2 "echo '/srv/nfs/larch *(ro,sync)' >/etc/exports.d/fs-nfs-01.exports"
on_node w2 "systemctl enable --now nfs-server >/dev/null 2>&1 && exportfs -ra"
on_node w2 "for s in nfs rpc-bind mountd; do firewall-cmd -q --permanent --add-service=\$s; firewall-cmd -q --add-service=\$s; done"

echo "Ready. w2 exports /srv/nfs/larch."
