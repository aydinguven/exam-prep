#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Nothing is created on the managed nodes by this task.
rm -rf "/home/$LAB_USER/rhce/dev-git-01" /opt/rhce/dev-git-01
exit 0
