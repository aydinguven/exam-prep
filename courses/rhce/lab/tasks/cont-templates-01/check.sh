#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
F=/etc/vanadium.conf

check "vanadium.yml passes the syntax check and templates/vanadium.conf.j2 exists" as_user "cd ~/rhce/cont-templates-01 && [ -f templates/vanadium.conf.j2 ] && ansible-playbook --syntax-check vanadium.yml"
check "/etc/vanadium.conf on w1 has node=w1, env=staging, workers=4 and role=primary" on_node w1 "grep -qx node=w1 $F && grep -qx env=staging $F && grep -qx workers=4 $F && grep -qx role=primary $F && ! grep -q role=replica $F"
check "/etc/vanadium.conf on w2 has node=w2, env=staging, workers=2 and role=replica" on_node w2 "grep -qx node=w2 $F && grep -qx env=staging $F && grep -qx workers=2 $F && grep -qx role=replica $F && ! grep -q role=primary $F"
check "The cpus line matches the number of CPUs of each node" bash -c "$BOTH" _ 'grep -qx "cpus=$(nproc --all)" /etc/vanadium.conf'
check "Both files have exactly two peer lines, one for w1 and one for w2, each with an IPv4 address" bash -c "$BOTH" _ '[ "$(grep -c "^peer=" /etc/vanadium.conf)" = 2 ] && grep -Eqx "peer=w1 [0-9]+\.[0-9]+\.[0-9]+\.[0-9]+" /etc/vanadium.conf && grep -Eqx "peer=w2 [0-9]+\.[0-9]+\.[0-9]+\.[0-9]+" /etc/vanadium.conf'
check "The first line is the comment Managed by Ansible and no line is empty or starts with a space" bash -c "$BOTH" _ 'head -n 1 /etc/vanadium.conf | grep -qx "# Managed by Ansible" && ! grep -Eq "^( |$)" /etc/vanadium.conf'
