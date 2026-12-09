#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, keep a copy of the file the task changes, then create three accounts to work on.
bash "$LAB_DIR/tasks/usr-accounts-02/reset.sh"

B=/root/rhcsa-backup/usr-accounts-02

for n in 4431 4432 4433 4434 4435; do
  if getent passwd "$n" >/dev/null 2>&1 || getent group "$n" >/dev/null 2>&1; then
    echo "UID or GID $n is already in use on this machine. The task needs 4431 to 4435 to be free." >&2
    exit 1
  fi
done

mkdir -p "$B"
chmod 700 /root/rhcsa-backup "$B"
cp -p /etc/login.defs "$B/login.defs"

groupadd -g 4431 kunzite
groupadd -g 4435 morganite

# beryl gets a real password hash, written directly so that no password quality rule can
# object. Without it the account would already count as locked.
rpm -q openssl >/dev/null 2>&1 || dnf -y install openssl >/dev/null
HASH="$(openssl passwd -6 Beryl-4432-lab)"
case "$HASH" in
  '$6$'*) ;;
  *) echo "openssl did not produce a SHA-512 password hash for beryl." >&2; exit 1 ;;
esac
useradd -u 4432 -m beryl
usermod -p "$HASH" beryl
useradd -u 4433 -m -G morganite agate
useradd -u 4434 -m quartz

echo "Ready. The users beryl, agate and quartz and the groups kunzite and morganite exist."
