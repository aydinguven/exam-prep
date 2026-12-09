#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/cfg-ansible-01/reset.sh"

# The project folder starts empty: writing ansible.cfg and the inventory is the task.
DIR="/home/$LAB_USER/rhce/cfg-ansible-01"
mkdir -p "$DIR"
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"
echo "Ready. Work in $DIR (it is empty)."
