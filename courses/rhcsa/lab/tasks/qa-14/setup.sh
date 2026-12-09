#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/qa-14/reset.sh"

# Client side: the automounter off, so that turning it on is part of the task. Its state is
# kept so that reset can put it back. nfs-utils and autofs are installed by the node preparation.
B=/root/rhcsa-backup/qa-14
mkdir -p "$B"
if systemctl is-enabled -q autofs 2>/dev/null; then touch "$B/autofs-was-enabled"; fi
if systemctl is-active -q autofs 2>/dev/null; then touch "$B/autofs-was-active"; fi
systemctl disable --now autofs >/dev/null 2>&1 || true

# Server side on w2: one read-write export.
on_node w2 "mkdir -p /srv/nfs/garonne /etc/exports.d && chmod 755 /srv/nfs && chmod 1777 /srv/nfs/garonne && echo 'garonne tide table, kept on the file server w2' >/srv/nfs/garonne/garonne.txt && chmod 644 /srv/nfs/garonne/garonne.txt"
on_node w2 "echo '/srv/nfs/garonne *(rw,sync)' >/etc/exports.d/qa-14.exports"
on_node w2 "systemctl enable --now nfs-server >/dev/null 2>&1 && exportfs -ra"
on_node w2 "for s in nfs rpc-bind mountd; do firewall-cmd -q --permanent --add-service=\$s; firewall-cmd -q --add-service=\$s; done"

echo "Ready. w2 exports /srv/nfs/garonne; autofs on cp1 is stopped and disabled."
