#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/run-boot-02

check "jade-default.txt names the target that was the default before the change" bash -c '[ "$(tr -d "[:space:]" <"$D/jade-default.txt")" = graphical.target ]'
check "The default boot target is multi-user.target" bash -c '[ "$(systemctl get-default)" = multi-user.target ]'
