#!/usr/bin/env bash
# Installs what the RHCSA tasks rely on, on cp1, w1 and w2. Safe to run again.
#   sudo bash ~/rhcsa-lab/prepare-nodes.sh
set -u

[ "$(id -u)" -eq 0 ] || { echo "Run with sudo." >&2; exit 1; }
LAB_DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
export LAB_DIR
# shellcheck source=/dev/null
source "$LAB_DIR/lib.sh"

PACKAGES="firewalld tuned chrony autofs nfs-utils flatpak at lvm2 dosfstools policycoreutils-python-utils setroubleshoot-server tar bzip2 man-pages vim-enhanced bash-completion e2fsprogs cronie"

fail=0
for node in cp1 w1 w2; do
  echo "== $node"
  if ! on_node "$node" true 2>/dev/null; then
    echo "  FAIL  cannot reach $node as root (is the VM running? did Lab setup finish?)"
    fail=1
    continue
  fi
  # A RHEL machine that is not registered has no repositories, and every dnf call would fail.
  if ! on_node "$node" "dnf repolist --enabled 2>/dev/null | grep -qi '^repo id'"; then
    echo "  FAIL  $node has no enabled package repositories. On Red Hat Enterprise Linux, register it first: ssh $node, then sudo subscription-manager register"
    fail=1
    continue
  fi
  if on_node "$node" "dnf -y -q install $PACKAGES"; then
    echo "  ok    packages installed"
  else
    echo "  FAIL  dnf could not install the packages (does $node reach the internet? on RHEL, is it registered: sudo subscription-manager register)"
    fail=1
    continue
  fi
  # firewalld's default zone allows ssh, so turning it on does not cut the connection.
  on_node "$node" "systemctl enable --now firewalld chronyd tuned atd >/dev/null 2>&1 && firewall-cmd --quiet --permanent --add-service=ssh && firewall-cmd --quiet --reload" &&
    echo "  ok    firewalld, chronyd, tuned and atd are running" || { echo "  FAIL  could not start the services"; fail=1; }
  on_node "$node" "mkdir -p /opt/rhcsa /root/rhcsa-backup"
done

echo
if [ "$fail" -eq 0 ]; then
  echo "The machines are ready. Check with:  sudo rhcsa doctor"
else
  echo "Something failed above. Fix it and run this script again."
fi
exit "$fail"
