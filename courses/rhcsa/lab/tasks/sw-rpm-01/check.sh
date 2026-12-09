#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export F=/etc/yum.repos.d/altair.repo

check "/etc/yum.repos.d/altair.repo defines a repository with the id altair" bash -c 'grep -q "^\[altair\]" "$F"'
check "The baseurl of altair is the directory /opt/rhcsa/sw-rpm-01/repo" bash -c 'sed -n "/^\[altair\]/,/^\[/p" "$F" | grep -Eq "^\s*baseurl\s*=\s*file:(//)?/opt/rhcsa/sw-rpm-01/repo/?\s*$"'
check "GPG checking is switched off for altair" bash -c 'sed -n "/^\[altair\]/,/^\[/p" "$F" | grep -Eiq "^\s*gpgcheck\s*=\s*(0|no|false|off)\s*$"'
check "dnf lists altair as an enabled repository" bash -c 'dnf repolist --enabled | awk "{print \$1}" | grep -qx altair'
check "The package quasar-tools is installed" bash -c 'rpm -q quasar-tools'
check "The package nebula-data is no longer installed" bash -c '[ -d /opt/rhcsa/sw-rpm-01/repo ] && ! rpm -q nebula-data'
