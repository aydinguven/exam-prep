#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/ckad/obs-monitor-01

check "cpu.txt contains only the name of the Pod that uses the most CPU" bash -c "[ \"\$(tr -d '[:space:]' < $DIR/cpu.txt)\" = 'thumbnailer' ]"
check "memory.txt contains only the name of the Pod that uses the most memory" bash -c "[ \"\$(tr -d '[:space:]' < $DIR/memory.txt)\" = 'session-cache' ]"
