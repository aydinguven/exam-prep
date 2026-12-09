#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Nothing is created on the managed nodes by this task. The project directory itself stays:
# the other tasks of the exam keep their files in it.
DIR="/home/$LAB_USER/rhce/exam-a"
rm -f "$DIR/ansible.cfg" "$DIR/inventory"
exit 0
