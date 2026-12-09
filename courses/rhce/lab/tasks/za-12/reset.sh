#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Nothing is created on the managed nodes by this task.
DIR="/home/$LAB_USER/rhce/exam-a"
rm -f "$DIR/avocet-vault.yml" "$DIR/avocet-vault-pass"
exit 0
