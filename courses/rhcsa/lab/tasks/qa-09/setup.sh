#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# No rule at the start; the group and the two users are created on w1.
bash "$LAB_DIR/tasks/qa-09/reset.sh"

# Several exam setups create accounts at the same moment: one lock per machine, fixed ids.
on_node w1 "flock /run/lock/rhcsa-exam-accounts groupadd -g 3420 thames"
on_node w1 "flock /run/lock/rhcsa-exam-accounts useradd -u 3421 -M -G thames tiber"
on_node w1 "flock /run/lock/rhcsa-exam-accounts useradd -u 3422 -M severn"
echo "Ready. Group thames and the users tiber and severn exist on w1."
