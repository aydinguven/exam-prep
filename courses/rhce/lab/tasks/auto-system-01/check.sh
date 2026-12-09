#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'

check "system.yml passes the syntax check" as_user "cd ~/rhce/auto-system-01 && ansible-playbook --syntax-check system.yml"
check "/etc/yum.repos.d/platinum.repo on both nodes defines the repository platinum with the base URL file:///srv/platinum-repo" bash -c "$BOTH" _ 'f=/etc/yum.repos.d/platinum.repo; grep -qx "\[platinum\]" $f && grep -Eq "^baseurl *= *file:///srv/platinum-repo/? *$" $f'
check "The repository platinum has GPG checking off and is enabled according to dnf on both nodes" bash -c "$BOTH" _ 'grep -Eiq "^gpgcheck *= *(0|false|no) *$" /etc/yum.repos.d/platinum.repo && dnf -q repolist --enabled | grep -qw platinum'
check "vsftpd is installed on both nodes" bash -c "$BOTH" _ 'rpm -q vsftpd'
check "vsftpd is running and enabled on both nodes" bash -c "$BOTH" _ 'systemctl is-active vsftpd && systemctl is-enabled vsftpd'
check "The firewall allows the ftp service now and permanently on both nodes" bash -c "$BOTH" _ 'firewall-cmd --query-service=ftp && firewall-cmd --permanent --query-service=ftp'
