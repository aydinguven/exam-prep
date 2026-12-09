#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The reset removes the daemon package from the managed nodes, so every host starts without it.
bash "$LAB_DIR/tasks/za-17/reset.sh"

DIR="/home/$LAB_USER/rhce/exam-a"
mkdir -p "$DIR"
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR"
echo "Ready. Work in $DIR."
