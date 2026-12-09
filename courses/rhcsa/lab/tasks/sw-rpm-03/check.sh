#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "The package tourmaline-utils is installed in version 1.0" bash -c '[ "$(rpm -q --qf "%{VERSION}\n" tourmaline-utils)" = 1.0 ]'
check "The installed version of amethyst-core is 2.0" bash -c '[ "$(rpm -q --qf "%{VERSION}\n" amethyst-core)" = 2.0 ]'
check "The package sapphire-docs is no longer installed" bash -c '[ -d /opt/rhcsa/sw-rpm-03 ] && ! rpm -q sapphire-docs'
