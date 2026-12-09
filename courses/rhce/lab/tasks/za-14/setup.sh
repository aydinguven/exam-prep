#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/za-14/reset.sh"

# Nothing to prepare besides the shared project directory: playbook and templates are the task.
DIR="/home/$LAB_USER/rhce/exam-a"
mkdir -p "$DIR"
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR"
echo "Ready. Work in $DIR."
