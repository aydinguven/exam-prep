#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "New accounts get a maximum age of 45, a minimum age of 3 and a warning period of 9 days by default" bash -c '[ "$(awk "\$1 == \"PASS_MAX_DAYS\" { v = \$2 } END { print v }" /etc/login.defs)" = 45 ] && [ "$(awk "\$1 == \"PASS_MIN_DAYS\" { v = \$2 } END { print v }" /etc/login.defs)" = 3 ] && [ "$(awk "\$1 == \"PASS_WARN_AGE\" { v = \$2 } END { print v }" /etc/login.defs)" = 9 ]'
check "onyx exists with a maximum age of 45, a minimum age of 3 and a warning period of 9 days" bash -c '[ "$(getent shadow onyx | cut -d: -f4-6)" = "3:45:9" ]'
check "The password of beryl is locked and still stored" bash -c 'getent shadow beryl | cut -d: -f2 | grep -Eq "^!+[$][0-9a-z]+[$].+"'
check "agate has the login shell /bin/sh" bash -c 'getent passwd agate | cut -d: -f7 | grep -Eqx "(/usr)?/bin/sh"'
check "kunzite is the only supplementary group of agate" bash -c '[ "$(id -gn agate)" = agate ] && [ "$(id -nG agate | tr " " "\n" | grep -vx agate | sort | tr "\n" " ")" = "kunzite " ]'
check "quartz and its home directory are gone" bash -c 'id beryl >/dev/null 2>&1 && ! getent passwd quartz >/dev/null && [ ! -e /home/quartz ]'
