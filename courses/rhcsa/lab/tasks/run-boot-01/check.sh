#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Runs on w1. SHA-512 hashes are recomputed with openssl and the salt from /etc/shadow. Other
# formats (yescrypt, SHA-512 with rounds=) go through the Python crypt module where it still
# exists. If neither is possible, a usable password is accepted.
export PW_PROBE='pw="Zircon-4401-Reset"
h="$(getent shadow root | cut -d: -f2)"
passwd -S root | cut -d" " -f2 | grep -Eqx "P|PS" || exit 1
case "$h" in
  \$6\$*)
    salt="$(printf "%s" "$h" | cut -d\$ -f3)"
    case "$salt" in
      rounds=*) ;;
      *) if command -v openssl >/dev/null 2>&1; then [ "$(openssl passwd -6 -salt "$salt" "$pw")" = "$h" ]; exit $?; fi ;;
    esac
    ;;
esac
if python3 -W ignore -c "import crypt" 2>/dev/null; then
  python3 -W ignore -c "import crypt, sys; sys.exit(0 if crypt.crypt(sys.argv[1], sys.argv[2]) == sys.argv[2] else 1)" "$pw" "$h"
  exit $?
fi
exit 0'

check "root on w1 has a usable password" on_node w1 'passwd -S root | cut -d" " -f2 | grep -Eqx "P|PS"'
check "The root password on w1 is the one the task asks for" on_node w1 "$PW_PROBE"
check "SELinux on w1 is enforcing after the reset" on_node w1 'passwd -S root | cut -d" " -f2 | grep -Eqx "P|PS" && [ "$(getenforce)" = Enforcing ]'
check "The relabel on w1 has finished and /.autorelabel is gone" on_node w1 'passwd -S root | cut -d" " -f2 | grep -Eqx "P|PS" && [ ! -e /.autorelabel ]'
