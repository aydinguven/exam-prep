#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "site.yml is unchanged" cmp -s "/home/$LAB_USER/rhce/nav-run-01/site.yml" /opt/rhce/nav-run-01/site.yml
check "tasks.txt lists the tasks of site.yml with the tags banner and marker" as_user "cd ~/rhce/nav-run-01 && grep -q 'Write the banner.*TAGS: \[banner\]' tasks.txt && grep -q 'Write the marker.*TAGS: \[marker\]' tasks.txt"
check "/etc/titanium-banner on w2 holds the line titanium banner: maintenance" on_node w2 "grep -qx 'titanium banner: maintenance' /etc/titanium-banner"
check "w2 has neither /etc/titanium-marker nor /etc/titanium-audit" on_node w2 "[ ! -e /etc/titanium-marker ] && [ ! -e /etc/titanium-audit ]"
check "w1 has none of the three titanium files" on_node w1 "[ ! -e /etc/titanium-banner ] && [ ! -e /etc/titanium-marker ] && [ ! -e /etc/titanium-audit ]"
