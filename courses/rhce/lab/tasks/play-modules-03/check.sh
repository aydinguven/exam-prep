#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/play-modules-03"

check "sumac.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check sumac.yml"
check "sshd_test.conf on both nodes has PermitRootLogin no as its only PermitRootLogin line" bash -c "$BOTH" _ 'grep -qx "PermitRootLogin no" /etc/sumac/sshd_test.conf && [ "$(grep -c PermitRootLogin /etc/sumac/sshd_test.conf)" = 1 ]'
check "sshd_test.conf on both nodes has MaxAuthTries 3 as its only MaxAuthTries line" bash -c "$BOTH" _ 'grep -qx "MaxAuthTries 3" /etc/sumac/sshd_test.conf && [ "$(grep -c MaxAuthTries /etc/sumac/sshd_test.conf)" = 1 ]'
check "All three Forwarding options are set to no on both nodes" bash -c "$BOTH" _ 'grep -qx "AllowTcpForwarding no" /etc/sumac/sshd_test.conf && grep -qx "AllowAgentForwarding no" /etc/sumac/sshd_test.conf && grep -qx "X11Forwarding no" /etc/sumac/sshd_test.conf'
check "The other four lines of sshd_test.conf are unchanged and the file still has nine lines on both nodes" bash -c "$BOTH" _ 'f=/etc/sumac/sshd_test.conf; [ "$(wc -l <$f)" = 9 ] && [ "$(sed -n 1p $f)" = "# sumac practice copy, not read by sshd" ] && grep -qx "#Port 22" $f && grep -qx "PasswordAuthentication yes" $f && grep -qx "Subsystem sftp /usr/libexec/openssh/sftp-server" $f'
check "/srv/sumac-data is a directory with owner root, group sumac and mode 2775 on both nodes" bash -c "$BOTH" _ '[ -d /srv/sumac-data ] && [ "$(stat -c "%U %G %a" /srv/sumac-data)" = "root sumac 2775" ]'
check "/srv/sumac-data has the SELinux type public_content_t and a persistent rule for it on both nodes" bash -c "$BOTH" _ '[ "$(stat -c %C /srv/sumac-data | cut -d: -f3)" = public_content_t ] && semanage fcontext -l -C | grep -F "/srv/sumac-data" | grep -q public_content_t'
check "/etc/sumac/data is a symbolic link to /srv/sumac-data on both nodes" bash -c "$BOTH" _ '[ -L /etc/sumac/data ] && [ "$(readlink /etc/sumac/data)" = /srv/sumac-data ]'
check "The archive is unpacked: /srv/sumac-data/sumac-docs/README.txt holds the line Sumac documentation on both nodes" bash -c "$BOTH" _ 'grep -qx "Sumac documentation" /srv/sumac-data/sumac-docs/README.txt && [ -f /srv/sumac-data/sumac-docs/notes/one.txt ]'
check "The unpacked files have the SELinux type public_content_t on both nodes" bash -c "$BOTH" _ '[ "$(stat -c %C /srv/sumac-data/sumac-docs/README.txt | cut -d: -f3)" = public_content_t ]'
