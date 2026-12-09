#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/exam-a"
DEVS='for n in cp1 w1; do on_node "$n" "$1" || exit 1; done'
# Runs on a host with USERS and PW set: every user's stored hash is SHA-512 and matches the password.
VERIFY='for u in $USERS; do h=$(getent shadow "$u" | cut -d: -f2); [ "${h#\$6\$}" != "$h" ] || exit 1; python3 -W ignore -c "import crypt, sys; sys.exit(0 if crypt.crypt(sys.argv[1], sys.argv[2]) == sys.argv[2] else 1)" "$PW" "$h" || exit 1; done'

check "lark.yml passes the syntax check with the vault password file" as_user "$P && ansible-playbook --syntax-check --vault-password-file avocet-vault-pass lark.yml"
check "lark-users.yml is unchanged and lark.yml reads it and avocet-vault.yml and names no user itself" as_user "$P && cmp -s lark-users.yml /opt/rhce/za-13/lark-users.yml && grep -q 'lark-users.yml' lark.yml && grep -q 'avocet-vault.yml' lark.yml && ! grep -Eqw 'robin|swift|ibis|stork' lark.yml"
check "robin and ibis exist on cp1 and w1 with the UIDs 3121 and 3123" bash -c "$DEVS" _ '[ "$(id -u robin)" = 3121 ] && [ "$(id -u ibis)" = 3123 ]'
check "robin and ibis are members of the group lark_devs on cp1 and w1" bash -c "$DEVS" _ 'id -nG robin | grep -qw lark_devs && id -nG ibis | grep -qw lark_devs'
check "swift and stork exist on w2 with the UIDs 3122 and 3124 and are members of the group lark_mgrs" on_node w2 '[ "$(id -u swift)" = 3122 ] && [ "$(id -u stork)" = 3124 ] && id -nG swift | grep -qw lark_mgrs && id -nG stork | grep -qw lark_mgrs'
check "The passwords of robin and ibis on cp1 and w1 are SHA-512 hashes of the developer password" bash -c 'for n in cp1 w1; do on_node "$n" "USERS=\"robin ibis\"; PW=Nest-4-Devs; $0" || exit 1; done' "$VERIFY"
check "The passwords of swift and stork on w2 are SHA-512 hashes of the manager password" bash -c 'on_node w2 "USERS=\"swift stork\"; PW=Roost-7-Mgrs; $0"' "$VERIFY"
check "robin exists on cp1 and swift on w2, w2 has no developers and cp1 and w1 have no managers" bash -c 'on_node cp1 "id robin" && on_node w2 "id swift && ! id robin && ! id ibis" && for n in cp1 w1; do on_node "$n" "! id swift && ! id stork" || exit 1; done'
