#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export DIR=/opt/ckad/mb-16

check "previous.log holds the complete output of an earlier run of container scanner, unchanged" bash -c '[ "$(sed "s/[[:space:]]*\$//" "$DIR/previous.log" | grep . | paste -sd "|")" = "depot scanner 2.4 starting|scanning dock 12|scan aborted: reader offline, code=DS-509" ]'
check "exit-code.txt holds only the last exit code of container scanner" bash -c '[ "$(tr -d "[:space:]" <"$DIR/exit-code.txt")" = "4" ]'
