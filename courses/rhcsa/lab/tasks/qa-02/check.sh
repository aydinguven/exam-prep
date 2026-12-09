#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "A repository with the id rhine is defined in /etc/yum.repos.d" bash -c 'grep -qs "^\[rhine\][[:space:]]*$" /etc/yum.repos.d/*.repo'
check "Repository rhine points at the directory /opt/rhcsa/qa-02/repo" bash -c 'sed -n "/^\[rhine\]/,/^\[/p" /etc/yum.repos.d/*.repo | grep -Eq "^[[:space:]]*baseurl[[:space:]]*=[[:space:]]*file:(//)?/opt/rhcsa/qa-02/repo/?[[:space:]]*$"'
check "Repository rhine is enabled and does not check package signatures" bash -c 'sed -n "/^\[rhine\]/,/^\[/p" /etc/yum.repos.d/*.repo | grep -Eiq "^[[:space:]]*gpgcheck[[:space:]]*=[[:space:]]*(0|no|false|off)[[:space:]]*$" && dnf -q repolist --enabled 2>/dev/null | cut -d" " -f1 | grep -qx rhine'
check "Package rhine-tools is installed" bash -c '[ -d /opt/rhcsa/qa-02/repo ] && rpm -q rhine-tools'
