#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/za-01/reset.sh"

# The project directory of the whole exam. Every setup of the exam creates it if it is missing
# and none removes it: the setups run side by side in no fixed order.
DIR="/home/$LAB_USER/rhce/exam-a"
mkdir -p "$DIR"
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR"
echo "Ready. Work in $DIR. Writing ansible.cfg and the inventory there is this task."
