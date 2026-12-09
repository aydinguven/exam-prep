#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# None of the accounts and no group yukon exist on w1 at the start.
bash "$LAB_DIR/tasks/qa-08/reset.sh"

on_node w1 "! getent passwd 3411 >/dev/null && ! getent passwd 3412 >/dev/null && ! getent group 3410 >/dev/null" || { echo "qa-08: UID 3411, UID 3412 or GID 3410 is already in use on w1." >&2; exit 1; }
echo "Ready. This task is done on w1."
