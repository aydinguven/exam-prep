#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "/opt/cka/xa-13/top-pod.txt holds the name of the backend Pod with the highest CPU usage" bash -c '[ "$(tr -d "[:space:]" < /opt/cka/xa-13/top-pod.txt)" = "quotes" ]'
