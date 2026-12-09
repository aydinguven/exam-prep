#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "The default boot target of w1 is multi-user.target" on_node w1 '[ "$(systemctl get-default)" = multi-user.target ]'
