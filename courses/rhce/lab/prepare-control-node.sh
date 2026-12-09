#!/usr/bin/env bash
# Makes cp1 an Ansible control node and gets w1 and w2 ready to be managed. Safe to run again.
#   sudo bash ~/rhce-lab/prepare-control-node.sh
set -u

[ "$(id -u)" -eq 0 ] || { echo "Run with sudo." >&2; exit 1; }
LAB_DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
export LAB_DIR
# shellcheck source=/dev/null
source "$LAB_DIR/lib.sh"
USER_HOME="$(getent passwd "$LAB_USER" | cut -d: -f6)"

fail=0
ok() { echo "  ok    $*"; }
bad() { echo "  FAIL  $*"; fail=1; }

# A RHEL machine that is not registered has no repositories, and every dnf call would fail.
has_repos() { on_node "$1" "dnf repolist --enabled 2>/dev/null | grep -qi '^repo id'"; }
for node in cp1 w1 w2; do
  has_repos "$node" || bad "$node has no enabled package repositories. On Red Hat Enterprise Linux, register it first: ssh $node, then sudo subscription-manager register"
done
if [ "$fail" -ne 0 ]; then echo; echo "Nothing was installed. Fix the lines above and run this again."; exit 1; fi

echo "== cp1 (control node)"
if dnf -y -q install ansible-core git python3-pip rhel-system-roles; then ok "ansible-core, git and the system roles are installed"
else bad "dnf could not install ansible-core, git, python3-pip and rhel-system-roles (does cp1 reach the internet? on RHEL, is it registered: sudo subscription-manager register)"; fi

# pip installs into /usr/local/bin, which sudo's PATH may leave out.
if { command -v ansible-navigator >/dev/null 2>&1 || [ -x /usr/local/bin/ansible-navigator ]; }; then ok "ansible-navigator is installed"
elif python3 -m pip install -q ansible-navigator; then ok "ansible-navigator installed from PyPI"
else bad "pip could not install ansible-navigator. Playbooks still run with ansible-playbook."; fi

for coll in ansible.posix community.general; do
  if [ -d "/usr/share/ansible/collections/ansible_collections/${coll%%.*}/${coll#*.}" ]; then ok "collection $coll is there"
  elif ansible-galaxy collection install -p /usr/share/ansible/collections "$coll" >/dev/null 2>&1; then ok "collection $coll installed"
  else bad "ansible-galaxy could not install $coll (does cp1 reach galaxy.ansible.com?)"; fi
done

# Without a container image to run in, ansible-navigator has to use the Ansible on cp1 itself.
if [ ! -e "$USER_HOME/.ansible-navigator.yml" ]; then
  cat >"$USER_HOME/.ansible-navigator.yml" <<'EOF'
---
ansible-navigator:
  execution-environment:
    enabled: false
  mode: stdout
  playbook-artifact:
    enable: false
EOF
  chown "$LAB_USER": "$USER_HOME/.ansible-navigator.yml"
  ok "wrote ~/.ansible-navigator.yml (no execution environment, plain output)"
fi
mkdir -p "$USER_HOME/rhce" /opt/rhce
chown "$LAB_USER": "$USER_HOME/rhce" /opt/rhce

for node in cp1 w1 w2; do
  echo "== $node"
  if ! on_node "$node" true 2>/dev/null; then
    bad "cannot reach $node as root (is the VM running? did Lab setup finish?)"
    continue
  fi
  if on_node "$node" "dnf -y -q install firewalld lvm2 tar policycoreutils-python-utils python3-libselinux python3-firewall"; then ok "packages the modules need are installed"
  else bad "dnf could not install the packages (does $node reach the internet? on RHEL, is it registered: sudo subscription-manager register)"; continue; fi
  # firewalld's default zone allows ssh, so turning it on does not cut the connection.
  on_node "$node" "systemctl enable --now firewalld >/dev/null 2>&1 && firewall-cmd --quiet --permanent --add-service=ssh && firewall-cmd --quiet --reload" &&
    ok "firewalld is running" || bad "could not start firewalld"
done

echo
if [ "$fail" -eq 0 ]; then
  echo "The control node is ready. Check with:  sudo rhce doctor"
else
  echo "Something failed above. Fix it and run this script again."
fi
exit "$fail"
