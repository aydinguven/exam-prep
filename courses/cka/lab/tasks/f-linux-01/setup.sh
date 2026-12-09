#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/cka/f-linux-01
BK=/root/cka-backup/f-linux-01
UNIT=cka-f-linux-01.service

rm -rf "$DIR"
mkdir -p "$DIR" "$BK"
chown -R "$LAB_USER": "$DIR"

# The ticket code is kept on cp1 (root only) for check.sh. It is reused when setup runs twice,
# so the journal on w1 never holds two different codes.
if [ ! -s "$BK/token" ]; then
  printf 'TK-%s\n' "$(od -An -N4 -tx1 /dev/urandom | tr -d ' \n')" >"$BK/token"
fi
chmod 600 "$BK/token"
TOKEN="$(cat "$BK/token")"

# A harmless one-shot service on w1 that prints the ticket code to the journal.
on_node w1 "printf '%s\n' '[Unit]' 'Description=CKA lab f-linux-01 ticket printer' '[Service]' 'Type=oneshot' 'RemainAfterExit=yes' 'ExecStart=/usr/bin/echo ticket code: $TOKEN' > /etc/systemd/system/$UNIT && systemctl daemon-reload && systemctl restart $UNIT"

wait_for 30 on_node w1 "journalctl -u $UNIT --no-pager | grep -q '$TOKEN'" || echo "Warning: the ticket code did not show up in the journal on w1" >&2
