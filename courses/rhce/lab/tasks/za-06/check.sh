#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

ALL='for n in cp1 w1 w2; do on_node "$n" "$1" || exit 1; done'

check "plover.yml passes the syntax check" as_user "cd ~/rhce/exam-a && ansible-playbook --syntax-check plover.yml"
check "/etc/yum.repos.d/plover.repo on all three hosts defines the repository plover with the name Plover local packages" bash -c "$ALL" _ 'f=/etc/yum.repos.d/plover.repo; grep -qx "\[plover\]" $f && grep -Eqx "name *= *Plover local packages" $f'
check "The base URL of the repository is file:///srv/plover-repo on all three hosts" bash -c "$ALL" _ 'grep -Eqx "baseurl *= *file:///srv/plover-repo/?" /etc/yum.repos.d/plover.repo'
check "The repository is enabled and its GPG check is off on all three hosts" bash -c "$ALL" _ 'f=/etc/yum.repos.d/plover.repo; grep -Eqix "enabled *= *(1|true|yes)" $f && grep -Eqix "gpgcheck *= *(0|false|no)" $f'
check "dnf reads the metadata of the repository plover on all three hosts" bash -c "$ALL" _ 'dnf -q --disablerepo="*" --enablerepo=plover makecache'
