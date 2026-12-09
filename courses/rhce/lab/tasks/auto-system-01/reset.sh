#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The repository file goes first, so that no dnf command below can trip over it.
for node in w1 w2; do
  on_node "$node" "
    rm -f /etc/yum.repos.d/platinum.repo
    systemctl disable --now vsftpd >/dev/null 2>&1
    dnf -y -q remove vsftpd >/dev/null 2>&1
    rm -rf /etc/vsftpd /srv/platinum-repo
    firewall-cmd --quiet --permanent --remove-service=ftp 2>/dev/null
    firewall-cmd --quiet --remove-service=ftp 2>/dev/null
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/auto-system-01"
exit 0
