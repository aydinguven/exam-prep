#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

S=/opt/rhcsa/nw-ip-01
A4=10.77.21.10/24
A6=fd00:77:21::10/64

# Only the two task addresses are taken away. The connection is never brought down and its
# first address, gateway and DNS are never written.
if [ -s "$S/connection" ] && [ -s "$S/device" ]; then
  CON="$(cat "$S/connection")"
  DEV="$(cat "$S/device")"
  M4="$(cat "$S/ipv4-method" 2>/dev/null)"
  M6="$(cat "$S/ipv6-method" 2>/dev/null)"
  if nmcli -f ipv4.addresses connection show "$CON" 2>/dev/null | grep -qF "$A4"; then
    nmcli connection modify "$CON" ${M4:+ipv4.method "$M4"} -ipv4.addresses "$A4" >/dev/null 2>&1 || nmcli connection modify "$CON" -ipv4.addresses "$A4" >/dev/null 2>&1 || true
  fi
  if nmcli -f ipv6.addresses connection show "$CON" 2>/dev/null | grep -qiF "$A6"; then
    nmcli connection modify "$CON" ${M6:+ipv6.method "$M6"} -ipv6.addresses "$A6" >/dev/null 2>&1 || nmcli connection modify "$CON" -ipv6.addresses "$A6" >/dev/null 2>&1 || true
  elif [ -n "$M6" ] && [ "$(nmcli -g ipv6.method connection show "$CON" 2>/dev/null)" != "$M6" ]; then
    nmcli connection modify "$CON" ipv6.method "$M6" >/dev/null 2>&1 || true
  fi
  nmcli device reapply "$DEV" >/dev/null 2>&1 || true
  ip -4 addr del "$A4" dev "$DEV" 2>/dev/null || true
  ip -6 addr del "$A6" dev "$DEV" 2>/dev/null || true
fi

# The made-up host. The cp1, w1 and w2 lines do not contain this word.
sed -i '/juniper/d' /etc/hosts 2>/dev/null || true

rm -rf "$S"
exit 0
