#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/za-10/reset.sh"

# Nothing to prepare besides the shared project directory: the role comes from the task before.
DIR="/home/$LAB_USER/rhce/exam-a"
mkdir -p "$DIR"
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR"
echo "Ready. Work in $DIR. The role gannet is installed there by the task before this one."
