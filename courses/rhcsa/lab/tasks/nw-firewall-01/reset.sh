#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

NET=10.77.31.0/24

systemctl unmask firewalld >/dev/null 2>&1 || true
systemctl enable --now firewalld >/dev/null 2>&1 || true

# Remove the task's rules one by one, from the running firewall and from the stored one.
# No reload: that would throw away runtime rules of other tasks.
for scope in "" "--permanent"; do
  firewall-cmd -q $scope --remove-service=imaps 2>/dev/null || true
  firewall-cmd -q $scope --remove-port=5180/tcp 2>/dev/null || true
  for action in reject drop; do
    firewall-cmd -q $scope --remove-rich-rule="rule family=\"ipv4\" source address=\"$NET\" $action" 2>/dev/null || true
  done
  for zone in block drop; do
    firewall-cmd -q $scope --zone="$zone" --remove-source="$NET" 2>/dev/null || true
  done
  # The way in must be open whatever happened.
  firewall-cmd -q $scope --add-service=ssh 2>/dev/null || true
done
exit 0
