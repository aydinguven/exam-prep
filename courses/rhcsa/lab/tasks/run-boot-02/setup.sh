#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/run-boot-02/reset.sh"

D=/opt/rhcsa/run-boot-02
mkdir -p "$D"
chmod a+rx /opt/rhcsa
chown "$LAB_USER": "$D"

# Only the link for later boots changes. Nothing is isolated, so the running system stays as
# it is. Without a display manager, graphical.target boots like multi-user.target.
systemctl set-default graphical.target >/dev/null 2>&1
[ "$(systemctl get-default)" = graphical.target ] || { echo "The default target could not be changed." >&2; exit 1; }

echo "Ready. The default boot target of cp1 has been changed."
