#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/fs-nfs-03/reset.sh"

# Client side: the packages, and the automounter off so that turning it on is part of the task.
rpm -q nfs-utils >/dev/null 2>&1 || dnf -y install nfs-utils >/dev/null
rpm -q autofs >/dev/null 2>&1 || dnf -y install autofs >/dev/null
B=/root/rhcsa-backup/fs-nfs-03
mkdir -p "$B"
if systemctl is-enabled -q autofs 2>/dev/null; then touch "$B/autofs-was-enabled"; fi
if systemctl is-active -q autofs 2>/dev/null; then touch "$B/autofs-was-active"; fi
systemctl disable --now autofs >/dev/null 2>&1 || true

if getent passwd 4460 >/dev/null 2>&1 || getent group 4460 >/dev/null 2>&1; then
  echo "UID or GID 4460 is already in use on cp1. The task needs it to be free." >&2
  exit 1
fi

# Server side on w2: the user, the home directory and one read-write export of it.
on_node w2 "rpm -q nfs-utils >/dev/null 2>&1 || dnf -y install nfs-utils >/dev/null"
on_node w2 "groupadd -g 4460 larimar && useradd -u 4460 -g larimar -M -d /rhome/larimar larimar"
on_node w2 "mkdir -p /rhome/larimar /etc/exports.d && chmod 755 /rhome && echo 'larimar field notes, kept on the file server w2' >/rhome/larimar/larimar-notes.txt && chown -R larimar:larimar /rhome/larimar && chmod 700 /rhome/larimar && chmod 644 /rhome/larimar/larimar-notes.txt"
on_node w2 "echo '/rhome/larimar *(rw,sync)' >/etc/exports.d/fs-nfs-03.exports"
on_node w2 "systemctl enable --now nfs-server >/dev/null 2>&1 && exportfs -ra"
on_node w2 "for s in nfs rpc-bind mountd; do firewall-cmd -q --permanent --add-service=\$s; firewall-cmd -q --add-service=\$s; done"

# The same user on cp1, same UID, with that home directory but without creating it here.
groupadd -g 4460 larimar
useradd -u 4460 -g larimar -M -d /rhome/larimar larimar

echo "Ready. w2 exports /rhome/larimar; the user larimar exists on cp1; autofs on cp1 is stopped and disabled."
