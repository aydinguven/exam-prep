#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/qa-19/reset.sh"

# Several exam setups create accounts at the same moment: one lock per machine, fixed ids.
flock /run/lock/rhcsa-exam-accounts useradd -u 3460 -m mekong
on_node w1 "flock /run/lock/rhcsa-exam-accounts useradd -u 3460 -m mekong"
echo "Ready. User mekong exists on cp1 and w1, without keys."
