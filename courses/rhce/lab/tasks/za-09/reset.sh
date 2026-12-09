#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Nothing is created on the managed nodes by this task. Only this task's role and collection
# go: other tasks of the exam keep their own roles in the same roles directory. Copies that an
# install without a target path would have put into the user's home directory go as well.
DIR="/home/$LAB_USER/rhce/exam-a"
rm -f "$DIR/requirements.yml"
rm -rf "$DIR/roles/gannet" "$DIR/collections/ansible_collections/gannet"
rmdir "$DIR/collections/ansible_collections" "$DIR/collections" 2>/dev/null
rm -rf "/home/$LAB_USER/.ansible/roles/gannet" "/home/$LAB_USER/.ansible/collections/ansible_collections/gannet"
rm -rf /opt/rhce/za-09
exit 0
