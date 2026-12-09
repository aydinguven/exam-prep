#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# 1. Remove every persistent net.ipv4.ip_forward setting on w2. The running value is
#    left at 1 so Pod networking on the node keeps working. Originals are kept under
#    /root/cka-backup/arch-infra-01/files/<full path> (first run only).
on_node w2 '
B=/root/cka-backup/arch-infra-01
mkdir -p "$B/files"
for f in /etc/sysctl.conf /etc/sysctl.d/*.conf; do
  [ -f "$f" ] || continue
  [ -L "$f" ] && continue
  if grep -Eq "^[[:space:]]*net\.ipv4\.ip_forward" "$f"; then
    [ -e "$B/files$f" ] || cp -p --parents "$f" "$B/files/"
    sed -i "/^[[:space:]]*net\.ipv4\.ip_forward/d" "$f"
  fi
done
sysctl -w net.ipv4.ip_forward=1 >/dev/null
'

# 2. Add a small swap file, switch it on, and make it permanent in /etc/fstab.
on_node w2 '
B=/root/cka-backup/arch-infra-01
mkdir -p "$B"
[ -e "$B/fstab" ] || cp -p /etc/fstab "$B/fstab"
sed -i "/swap-cka\.img/d" /etc/fstab
[ -z "$(tail -c1 /etc/fstab)" ] || echo >> /etc/fstab
echo "/swap-cka.img none swap sw 0 0" >> /etc/fstab
if ! grep -q "^/swap-cka.img" /proc/swaps; then
  rm -f /swap-cka.img
  dd if=/dev/zero of=/swap-cka.img bs=1M count=64 status=none
  chmod 600 /swap-cka.img
  mkswap /swap-cka.img >/dev/null
  swapon /swap-cka.img
fi
'

if ! on_node w2 'grep -q "^/swap-cka.img" /proc/swaps'; then
  echo "Could not enable the swap file on w2." >&2
  exit 1
fi
