#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "User mekong on cp1 has an SSH key pair" bash -c 'for f in /home/mekong/.ssh/id_*.pub; do [ -s "$f" ] && [ -s "${f%.pub}" ] && exit 0; done; exit 1'
check "mekong logs in from cp1 to w1 as mekong with the key and no password" bash -c 'cd / && timeout 25 runuser -u mekong -- ssh -n -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR mekong@w1 true'
check "A login shell of mekong on cp1 has the umask 027" bash -c '[ "$(cd / && timeout 15 runuser -l mekong -c umask </dev/null 2>/dev/null | tail -n 1)" = 0027 ]'
