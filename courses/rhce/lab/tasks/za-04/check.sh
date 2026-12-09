#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/exam-a"
PY="cd ~/rhce/exam-a && python3 -c"
LOAD="import yaml; c = yaml.safe_load(open('ansible-navigator.yml'))['ansible-navigator']"
OTHERS='for n in cp1 w1; do on_node "$n" "$1" || exit 1; done'

check "osprey.yml is unchanged" cmp -s "/home/$LAB_USER/rhce/exam-a/osprey.yml" /opt/rhce/za-04/osprey.yml
check "osprey.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check osprey.yml"
check "ansible-navigator.yml in the project directory disables the execution environment" as_user "$PY \"$LOAD; assert c['execution-environment']['enabled'] is False\""
check "ansible-navigator.yml sets the mode stdout" as_user "$PY \"$LOAD; assert c['mode'] == 'stdout'\""
check "ansible-navigator.yml switches playbook artifacts off" as_user "$PY \"$LOAD; assert c['playbook-artifact']['enable'] is False\""
check "/etc/osprey-banner on w2 holds the line osprey banner: maintenance" on_node w2 "grep -qx 'osprey banner: maintenance' /etc/osprey-banner"
check "w2 has the banner and neither /etc/osprey-marker nor /etc/osprey-audit" on_node w2 "[ -e /etc/osprey-banner ] && [ ! -e /etc/osprey-marker ] && [ ! -e /etc/osprey-audit ]"
check "w2 has the banner and w1 and cp1 have none of the three osprey files" bash -c "on_node w2 '[ -e /etc/osprey-banner ]' && $OTHERS" _ '[ ! -e /etc/osprey-banner ] && [ ! -e /etc/osprey-marker ] && [ ! -e /etc/osprey-audit ]'
