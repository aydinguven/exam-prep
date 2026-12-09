#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Group yukon exists on w1 with GID 3410" on_node w1 '[ "$(getent group yukon | cut -d: -f3)" = 3410 ]'
check "User indus has UID 3411 and yukon as a supplementary group" on_node w1 '[ "$(id -u indus)" = 3411 ] && id -nG indus | tr " " "\n" | grep -qx yukon && [ "$(id -gn indus)" != yukon ]'
check "User ganges has UID 3412, the shell /sbin/nologin and is not in yukon" on_node w1 '[ "$(id -u ganges)" = 3412 ] && getent passwd ganges | cut -d: -f7 | grep -Eqx "(/usr)?/sbin/nologin" && ! id -nG ganges | tr " " "\n" | grep -qx yukon'
check "The password of indus expires after 60 days" on_node w1 '[ "$(getent shadow indus | cut -d: -f5)" = 60 ]'
check "User indus has a password and must change it at the next login" on_node w1 'getent shadow indus | cut -d: -f2 | grep -q "^[$]" && [ "$(getent shadow indus | cut -d: -f3)" = 0 ]'
