#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-16
DIR=/opt/ckad/ma-16

check "tracker.log contains the complete log of container tracker of Pod dispatch and nothing else" bash -c "diff <(kubectl -n $NS logs dispatch -c tracker) <(grep . $DIR/tracker.log) && [ \"\$(grep -c . $DIR/tracker.log)\" = '10' ]"
check "most-restarts.txt holds only the name of the Pod labelled app=packer with the most restarts" bash -c "[ \"\$(tr -d '[:space:]' < $DIR/most-restarts.txt)\" = 'packer-2' ]"
