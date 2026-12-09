#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Nothing is created on the managed nodes by this task.
rm -rf "/home/$LAB_USER/rhce/exam-a/kestrel" /opt/rhce/za-05
exit 0
