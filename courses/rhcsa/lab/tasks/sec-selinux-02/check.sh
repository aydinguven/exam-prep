#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/sec-selinux-02

check "SELinux is enforcing now" bash -c '[ "$(getenforce)" = Enforcing ]'
check "SELinux is enforcing after a reboot" bash -c 'grep -Eq "^SELINUX=enforcing[[:space:]]*\$" /etc/selinux/config && ! grep -Eq "^SELINUX=(permissive|disabled)" /etc/selinux/config'
check "sunstone-file.txt holds the SELinux type of /etc/shadow" bash -c 't="$(stat -c %C /etc/shadow | cut -d: -f3)" && [ -n "$t" ] && [ "$(tr -d "[:space:]" <"$D/sunstone-file.txt")" = "$t" ]'
check "sunstone-process.txt holds the SELinux type of the crond process" bash -c 't="$(ps -C crond -o label= | head -n 1 | cut -d: -f3)" && [ -n "$t" ] && [ "$(tr -d "[:space:]" <"$D/sunstone-process.txt")" = "$t" ]'
