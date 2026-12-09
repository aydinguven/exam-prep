#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The reset takes the port label and the boolean back, so every host starts without them.
bash "$LAB_DIR/tasks/za-11/reset.sh"

DIR="/home/$LAB_USER/rhce/exam-a"
mkdir -p "$DIR"
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR"
echo "Ready. Work in $DIR."
