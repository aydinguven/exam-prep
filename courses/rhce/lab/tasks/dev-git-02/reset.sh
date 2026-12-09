#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Nothing is created on the managed nodes by this task.
rm -rf "/home/$LAB_USER/rhce/dev-git-02" /opt/rhce/dev-git-02
exit 0
