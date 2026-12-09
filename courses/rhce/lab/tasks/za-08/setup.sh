#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/za-08/reset.sh"

DIR="/home/$LAB_USER/rhce/exam-a"
mkdir -p "$DIR"
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR"

# The hosts start out different: w1 is the primary and has a seed file, w2 is a standby without one.
on_node w1 "mkdir -p /opt/curlew && echo source=seed >/opt/curlew/seed.conf && echo primary >/etc/curlew-role && chmod 0644 /opt/curlew/seed.conf /etc/curlew-role"
on_node w2 "echo standby >/etc/curlew-role && chmod 0644 /etc/curlew-role"
echo "Ready. Work in $DIR."
