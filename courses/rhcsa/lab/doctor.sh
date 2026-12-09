# Health checks that belong to this course. Sourced by `rhcsa doctor` after the checks every
# course shares (ssh from cp1 to w1 and w2). Use doc_ok, doc_warn and doc_fail to report.

  # System, SELinux, firewall, tools and disks on every machine
  local node facts
  for node in cp1 w1 w2; do
    facts="$(on_node "$node" '
      . /etc/os-release
      echo "os=${ID_LIKE:-} ${ID:-} ${VERSION_ID:-}"
      echo "repos=$(dnf repolist --enabled 2>/dev/null | grep -ci "^repo id")"
      echo "selinux=$(getenforce 2>/dev/null)"
      echo "firewalld=$(systemctl is-active firewalld 2>/dev/null)"
      missing=""
      for c in firewall-cmd tuned-adm chronyc automount flatpak at lvcreate mkfs.vfat semanage showmount; do
        command -v "$c" >/dev/null 2>&1 || missing="$missing $c"
      done
      echo "missing=$missing"
      echo "disks=$(lsblk -dn -o TYPE | grep -c disk)"
    ' 2>/dev/null)"
    if [ -z "$facts" ]; then
      doc_fail "$node did not answer"
      continue
    fi
    case "$(printf '%s\n' "$facts" | sed -n 's/^os=//p')" in
      *rhel*10*|*rhel*10.*) doc_ok "$node runs a RHEL 10 family system" ;;
      *) doc_warn "$node: $(printf '%s\n' "$facts" | sed -n 's/^os=//p') is not a RHEL 10 family system" ;;
    esac
    if [ "$(printf '%s\n' "$facts" | sed -n 's/^repos=//p')" -gt 0 ] 2>/dev/null; then doc_ok "$node: package repositories are enabled"
    else doc_fail "$node: no enabled package repositories (on RHEL: sudo subscription-manager register on $node)"; fi
    if [ "$(printf '%s\n' "$facts" | sed -n 's/^selinux=//p')" = Enforcing ]; then doc_ok "$node: SELinux is enforcing"
    else doc_warn "$node: SELinux is not enforcing (a task may have left it so: sudo setenforce 1)"; fi
    if [ "$(printf '%s\n' "$facts" | sed -n 's/^firewalld=//p')" = active ]; then doc_ok "$node: firewalld is running"
    else doc_fail "$node: firewalld is not running (run prepare-nodes.sh)"; fi
    if [ -z "$(printf '%s\n' "$facts" | sed -n 's/^missing=//p' | tr -d ' ')" ]; then doc_ok "$node: the tools the tasks use are installed"
    else doc_fail "$node: missing$(printf '%s\n' "$facts" | sed -n 's/^missing=//p') (run prepare-nodes.sh)"; fi
    if [ "$(printf '%s\n' "$facts" | sed -n 's/^disks=//p')" -ge 3 ] 2>/dev/null; then doc_ok "$node: has its two extra disks"
    else doc_fail "$node: fewer than two extra disks; the storage tasks need two empty 10 GB disks"; fi
  done
