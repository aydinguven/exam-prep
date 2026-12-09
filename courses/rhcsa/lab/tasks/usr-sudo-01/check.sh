#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export E=/root/rhcsa-backup/usr-sudo-01

check "/etc/sudoers.d/andromeda exists, belongs to root and has mode 0440" bash -c '[ "$(stat -c "%U %a" /etc/sudoers.d/andromeda)" = "root 440" ]'
check "visudo -c reports no error in the sudo configuration" bash -c '[ -f /etc/sudoers.d/andromeda ] && visudo -c'
check "spica, a member of andromeda, may run every command as any user without a password" bash -c 'sudo -l -U spica | grep -Eq "\(ALL( : ALL)?\) NOPASSWD: ALL"'
check "regulus may run systemctl restart chronyd and journalctl as root" bash -c 'out="$(sudo -l -U regulus)" && echo "$out" | grep -q "(root).*/usr/bin/systemctl restart chronyd" && echo "$out" | grep -q "/usr/bin/journalctl"'
check "regulus is asked for a password and may run nothing else" bash -c 'out="$(sudo -l -U regulus)" && echo "$out" | grep -q "/usr/bin/systemctl restart chronyd" && ! echo "$out" | grep -Eq "NOPASSWD|\) ALL(,.*)?\$|, ALL(,.*)?\$"'
check "/etc/sudoers itself is unchanged" bash -c '[ -s "$E/sudoers.sha256" ] && [ "$(sha256sum /etc/sudoers | cut -d" " -f1)" = "$(cat "$E/sudoers.sha256")" ]'
