#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "tiber runs /usr/bin/systemctl as root through sudo without a password" on_node w1 'cd / && [ "$(runuser -u tiber -- sudo -n /usr/bin/systemctl --version | head -n 1 | cut -d" " -f1)" = systemd ]'
check "tiber runs /usr/bin/journalctl as root through sudo without a password" on_node w1 'cd / && [ "$(runuser -u tiber -- sudo -n /usr/bin/journalctl --version | head -n 1 | cut -d" " -f1)" = systemd ]'
check "tiber can run no other command through sudo" on_node w1 'cd / && runuser -u tiber -- sudo -n /usr/bin/systemctl --version >/dev/null && ! runuser -u tiber -- sudo -n /usr/bin/id && ! runuser -u tiber -- sudo -n /usr/bin/cat /etc/hostname && ! sudo -l -U tiber | grep -Eq "(\)|:|,) *ALL *(,|$)"'
check "severn, who is not in thames, has no sudo rights" on_node w1 'sudo -l -U tiber | grep -q "/usr/bin/systemctl" && sudo -l -U severn | grep -q "not allowed to run sudo"'
