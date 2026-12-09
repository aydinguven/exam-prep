#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "The group gemini exists with GID 4270" bash -c '[ "$(getent group gemini | cut -d: -f3)" = 4270 ]'
check "castor has UID 4271 and gemini as a supplementary group" bash -c '[ "$(id -u castor)" = 4271 ] && id -nG castor | tr " " "\n" | grep -qx gemini && [ "$(id -gn castor)" != gemini ]'
check "pollux is a member of gemini and has the login shell /sbin/nologin" bash -c 'id -nG pollux | tr " " "\n" | grep -qx gemini && getent passwd pollux | cut -d: -f7 | grep -Eqx "(/usr)?/sbin/nologin"'
check "mira exists and is not a member of gemini" bash -c 'id mira && ! id -nG mira | tr " " "\n" | grep -qx gemini'
check "The account mira expires on 2027-12-31" bash -c '[ "$(getent shadow mira | cut -d: -f8)" = "$(( $(date -u -d 2027-12-31 +%s) / 86400 ))" ]'
check "castor has a password set" bash -c 'getent shadow castor | cut -d: -f2 | grep -q "^[$]"'
check "The password of castor has a minimum age of 2, a maximum age of 60 and a warning period of 10 days" bash -c '[ "$(getent shadow castor | cut -d: -f4-6)" = "2:60:10" ]'
check "castor must change the password at the next login" bash -c '[ "$(getent shadow castor | cut -d: -f3)" = 0 ]'
