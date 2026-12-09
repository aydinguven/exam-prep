#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Runs on w1. Only the values the task added are taken away. The connection is never brought
# down, and its address, gateway and method are never written.
UNDO="$(cat <<'EOF'
S=/opt/rhcsa/nw-ip-02
DNS=149.112.112.112
DOM=lapis.test

# The host name as setup found it; w1 if nothing was recorded.
H="$(cat "$S/hostname" 2>/dev/null)"
[ -n "$H" ] || H=w1
CUR="$(hostnamectl --static 2>/dev/null)"
if [ "$CUR" = "w1.$DOM" ] || { [ -s "$S/hostname" ] && [ "$CUR" != "$H" ]; }; then
  hostnamectl set-hostname "$H" >/dev/null 2>&1 || true
fi

if [ -s "$S/connection" ] && [ -s "$S/device" ]; then
  CON="$(cat "$S/connection")"
  DEV="$(cat "$S/device")"
  CHANGED=0
  if nmcli -g ipv4.dns-search connection show "$CON" 2>/dev/null | tr ',' '\n' | grep -qx "$DOM" && ! tr ',' '\n' <"$S/profile-search" 2>/dev/null | grep -qx "$DOM"; then
    nmcli connection modify "$CON" -ipv4.dns-search "$DOM" >/dev/null 2>&1 || true
    CHANGED=1
  fi
  if nmcli -g ipv4.dns connection show "$CON" 2>/dev/null | tr ',' '\n' | grep -qx "$DNS" && ! tr ',' '\n' <"$S/profile-dns" 2>/dev/null | grep -qx "$DNS"; then
    nmcli connection modify "$CON" -ipv4.dns "$DNS" >/dev/null 2>&1 || true
    CHANGED=1
  fi
  if [ "$CHANGED" = 1 ]; then nmcli device reapply "$DEV" >/dev/null 2>&1 || true; fi
fi

# The made-up host. The cp1, w1 and w2 lines do not contain this word.
sed -i '/moonstone/d' /etc/hosts 2>/dev/null || true

rm -rf "$S"
exit 0
EOF
)"
on_node w1 "$UNDO" >/dev/null 2>&1 || true
exit 0
