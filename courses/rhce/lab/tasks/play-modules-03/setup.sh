#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/play-modules-03/reset.sh"

DIR="/home/$LAB_USER/rhce/play-modules-03"
SRC="/opt/rhce/play-modules-03"
mkdir -p "$DIR" "$SRC"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
cat >"$DIR/inventory" <<'EOF'
[fileservers]
w1
w2
EOF

# An archive on the control node for the playbook to unpack on the nodes.
mkdir -p "$SRC/build/sumac-docs/notes"
echo 'Sumac documentation' >"$SRC/build/sumac-docs/README.txt"
echo 'First note' >"$SRC/build/sumac-docs/notes/one.txt"
tar -czf "$SRC/sumac-docs.tar.gz" --owner=0 --group=0 -C "$SRC/build" sumac-docs
rm -rf "$SRC/build"
chown -R "$LAB_USER": "/home/$LAB_USER/rhce" "$SRC"

# A practice copy in the style of sshd_config. The real /etc/ssh/sshd_config is never touched.
for node in w1 w2; do
  on_node "$node" "mkdir -p /etc/sumac && printf '%s\n' '# sumac practice copy, not read by sshd' '#Port 22' '#PermitRootLogin prohibit-password' '#MaxAuthTries 6' 'PasswordAuthentication yes' 'AllowTcpForwarding yes' 'AllowAgentForwarding yes' 'X11Forwarding yes' 'Subsystem sftp /usr/libexec/openssh/sftp-server' >/etc/sumac/sshd_test.conf && chmod 0600 /etc/sumac/sshd_test.conf"
done
echo "Ready. Work in $DIR. The archive is $SRC/sumac-docs.tar.gz."
