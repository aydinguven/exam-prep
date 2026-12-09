#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The lab machines have no root password: lock the account again. The hash stays in place
# behind the lock mark; the password is never deleted, which would leave root without one.
on_node w1 "passwd -l root" >/dev/null 2>&1 || true
exit 0
