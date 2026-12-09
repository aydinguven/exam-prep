# Health checks that belong to this course. Sourced by `rhce doctor` after the checks every
# course shares (ssh from cp1 to w1 and w2). Use doc_ok, doc_warn and doc_fail to report.

  # Control node
  local tool ver
  if command -v ansible-playbook >/dev/null 2>&1; then
    ver="$(ansible --version 2>/dev/null | head -n 1)"
    doc_ok "cp1: $ver"
  else
    doc_fail "cp1: ansible-core is not installed (run prepare-control-node.sh)"
  fi
  if { command -v ansible-navigator >/dev/null 2>&1 || [ -x /usr/local/bin/ansible-navigator ]; }; then doc_ok "cp1: ansible-navigator is installed"
  else doc_warn "cp1: ansible-navigator is not installed; playbooks run with ansible-playbook only"; fi
  for tool in git ansible-galaxy ansible-vault ansible-doc; do
    command -v "$tool" >/dev/null 2>&1 || doc_fail "cp1: $tool is missing (run prepare-control-node.sh)"
  done
  for tool in ansible/posix community/general; do
    if [ -d "/usr/share/ansible/collections/ansible_collections/$tool" ]; then doc_ok "cp1: collection ${tool/\//.} is installed"
    else doc_fail "cp1: collection ${tool/\//.} is missing (run prepare-control-node.sh)"; fi
  done
  if [ -d /usr/share/ansible/roles ] && ls /usr/share/ansible/roles | grep -q system-roles; then doc_ok "cp1: system roles are installed"
  else doc_warn "cp1: the system roles are not installed (package rhel-system-roles)"; fi

  # Managed nodes answer Ansible as the lab user, with sudo
  if command -v ansible >/dev/null 2>&1; then
    if as_user "ANSIBLE_HOST_KEY_CHECKING=False ansible -i w1,w2 all -b -m ansible.builtin.ping" >/dev/null 2>&1; then
      doc_ok "w1 and w2 answer Ansible as $LAB_USER, with privilege escalation"
    else
      doc_fail "w1 or w2 does not answer 'ansible -m ping' as $LAB_USER with become"
    fi
  fi

  # Firewall and SELinux on every machine
  local node facts
  for node in cp1 w1 w2; do
    facts="$(on_node "$node" 'echo "$(getenforce 2>/dev/null) $(systemctl is-active firewalld 2>/dev/null)"' 2>/dev/null)"
    case "$facts" in
      "Enforcing active") doc_ok "$node: SELinux is enforcing and firewalld is running" ;;
      "") doc_fail "$node did not answer" ;;
      *) doc_warn "$node: SELinux/firewalld state is '$facts' (expected 'Enforcing active')" ;;
    esac
  done
