#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/sw-rpm-02

check "dnf lists rigel as an enabled repository" bash -c 'dnf repolist --enabled | awk "{print \$1}" | grep -qx rigel'
check "dnf can read the packages of rigel" bash -c 'dnf -q --refresh --repo rigel repoquery pulsar | grep -q "2.0-1"'
check "The installed version of pulsar is 2.0" bash -c '[ "$(rpm -q --qf "%{VERSION}" pulsar)" = 2.0 ]'
check "The package that provides /usr/bin/magnetar-scan is installed" bash -c 'rpm -q magnetar && [ -x /usr/bin/magnetar-scan ]'
check "rigel-owner.txt holds the name of that package" bash -c '[ "$(tr -d "[:space:]" <"$D/rigel-owner.txt")" = magnetar ]'
