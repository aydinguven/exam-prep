#!/usr/bin/env bash
# Shared helpers for task scripts. Sourced by setup.sh, check.sh and reset.sh:
#   source "$LAB_DIR/lib.sh"
# Scripts are run by `@@CMD@@` as root on cp1 with KUBECONFIG pointing at admin.conf.

[ -f /etc/@@CMD@@-lab.conf ] && . /etc/@@CMD@@-lab.conf
LAB_USER="${LAB_USER:-@@LAB_USER@@}"
export LAB_USER

# on_node <node> <command string>
# Runs the command as root on the given node (cp1, w1 or w2).
on_node() {
  local node="$1"
  shift
  if [ "$node" = "$(hostname -s)" ]; then
    bash -c "$*"
  else
    ssh -n -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new \
      -o UserKnownHostsFile=/root/.ssh/@@CMD@@_known_hosts \
      -i "/home/$LAB_USER/.ssh/id_ed25519" "$LAB_USER@$node" "sudo bash -c $(printf '%q' "$*")"
  fi
}
export -f on_node

# wait_for <seconds> <command...>
# Retries the command every 2 seconds until it succeeds or the time runs out.
wait_for() {
  local limit="$1"
  shift
  local waited=0
  until "$@" >/dev/null 2>&1; do
    sleep 2
    waited=$((waited + 2))
    [ "$waited" -ge "$limit" ] && return 1
  done
  return 0
}
export -f wait_for

# fresh_ns <namespace>
# Deletes the namespace if present and creates it empty. Use at the top of setup.sh.
fresh_ns() {
  kubectl delete namespace "$1" --ignore-not-found --wait=true --timeout=90s >/dev/null
  kubectl create namespace "$1" >/dev/null
}
export -f fresh_ns
#@@BEGIN NOT_KUBERNETES

# spare_disk [n]
# Prints the n-th (default: first) extra disk of this machine, for example /dev/sdb: a whole disk
# of 1 GB or more that does not hold the root file system. Device names differ between
# hypervisors, so tasks never write one down; they ask here.
spare_disk() {
  local n="${1:-1}" root
  root="$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" 2>/dev/null | head -n 1)"
  lsblk -dn -b -o NAME,TYPE,SIZE | awk -v root="$root" '$2 == "disk" && $1 != root && $3 >= 1073741824 { print "/dev/" $1 }' | sed -n "${n}p"
}
export -f spare_disk

# wipe_disk <device>
# Makes an extra disk empty again: unmounts and swaps off everything on it, removes volume groups
# that live on it, and wipes every signature. For setup.sh and reset.sh. Lines in /etc/fstab are
# the task's own to remove (fstab_drop).
wipe_disk() {
  local dev="$1" node vg
  [ -b "$dev" ] || return 1
  for node in $(lsblk -ln -o PATH "$dev" | tac); do
    swapoff "$node" 2>/dev/null || true
    umount -f "$node" 2>/dev/null || true
  done
  for vg in $(pvs --noheadings -o vg_name $(lsblk -ln -o PATH "$dev") 2>/dev/null | sort -u); do
    vgremove -ff -y "$vg" >/dev/null 2>&1 || true
  done
  for node in $(lsblk -ln -o PATH "$dev" | tac); do
    pvremove -ff -y "$node" >/dev/null 2>&1 || true
    wipefs -a "$node" >/dev/null 2>&1 || true
  done
  partprobe "$dev" 2>/dev/null || true
  udevadm settle 2>/dev/null || true
}
export -f wipe_disk

# fstab_drop <text>
# Removes every /etc/fstab line that contains the text (a mount point, a label) and tells systemd.
fstab_drop() {
  [ -n "${1:-}" ] || return 1
  local new
  new="$(mktemp)"
  # One at a time: mock exam setups run side by side and several edit this file.
  (
    flock 9
    grep -vF -- "$1" /etc/fstab >"$new" || true
    cat "$new" >/etc/fstab
  ) 9>/run/lock/lab-fstab.lock
  rm -f "$new"
  systemctl daemon-reload
}
export -f fstab_drop
#@@END NOT_KUBERNETES

# as_user <command string>
# Runs the command as the lab user (the one who logs in on cp1), from their home directory.
# Images built with rootless podman live in that user's own store, not root's, so checks on
# images go through this: as_user "podman image exists localhost/shop:1.0"
as_user() {
  local uid rt=""
  uid="$(id -u "$LAB_USER")"
  [ -d "/run/user/$uid" ] && rt="XDG_RUNTIME_DIR=/run/user/$uid"
  sudo -H -u "$LAB_USER" env $rt bash -c "cd ~ && $*"
}
export -f as_user

# check "<what is being verified>" <command...>
# Passes when the command exits 0. One `check` line per entry under "## Checks" in task.md.
check() {
  local desc="$1"
  shift
  if [ -n "${TRAINER_DETAILS_FILE:-}" ]; then
    _trainer_check_detailed "$desc" "$@"
    return 0
  fi
  if [ "${TRAINER_VERBOSE:-0}" = "1" ]; then
    local out rc=0
    out="$("$@" 2>&1)" || rc=$?
    if [ "$rc" -eq 0 ]; then
      printf '  \033[32mPASS\033[0m  %s\n' "$desc"
      printf '1' >>"${TRAINER_BITS_FILE:-/dev/null}"
    else
      printf '  \033[31mFAIL\033[0m  %s\n' "$desc"
      printf '        cmd (exit %d): %s\n' "$rc" "$*"
      if [ -n "$out" ]; then
        printf '%s\n' "$out" | head -n 12 | sed 's/^/        | /'
      fi
      printf '0' >>"${TRAINER_BITS_FILE:-/dev/null}"
    fi
  else
    if "$@" >/dev/null 2>&1; then
      printf '  \033[32mPASS\033[0m  %s\n' "$desc"
      printf '1' >>"${TRAINER_BITS_FILE:-/dev/null}"
    else
      printf '  \033[31mFAIL\033[0m  %s\n' "$desc"
      printf '0' >>"${TRAINER_BITS_FILE:-/dev/null}"
    fi
  fi
}

# --- Detailed checks (@@CMD@@ check --details) -------------------------------------------------
# The app asks for these so it can say what a failed check found. A check's result must be the
# same with and without details: the command runs once, the same way, only its output is kept.

# _trainer_run <outfile> <tracefile> <command...>
# Runs the command with its output in <outfile>. A `bash -c` command also leaves an execution
# trace in <tracefile>, on its own file descriptor so it can never mix into what the script reads.
_trainer_run() {
  local out="$1" trace="$2"
  shift 2
  : >"$trace"
  if [ "${1:-}" = "bash" ] && [ "${2:-}" = "-c" ]; then
    shift 2
    PS4='+ ' BASH_XTRACEFD=7 bash -x -c "$@" >"$out" 2>&1 7>"$trace"
  else
    "$@" >"$out" 2>&1
  fi
}

# _trainer_b64: base64 of stdin on one line, or "-" when empty.
_trainer_b64() {
  local v
  v="$(base64 | tr -d '\n')"
  printf '%s' "${v:--}"
}

_trainer_check_detailed() {
  local desc="$1"
  shift
  local out trace rc=0 late=0 idx
  out="$(mktemp)"
  trace="$(mktemp)"
  idx="$(wc -c <"${TRAINER_BITS_FILE:-/dev/null}" 2>/dev/null | tr -d '[:space:]')"
  _trainer_run "$out" "$trace" "$@" || rc=$?
  if [ "$rc" -eq 0 ]; then
    printf '  \033[32mPASS\033[0m  %s\n' "$desc"
    printf '1' >>"${TRAINER_BITS_FILE:-/dev/null}"
  else
    printf '  \033[31mFAIL\033[0m  %s\n' "$desc"
    printf '0' >>"${TRAINER_BITS_FILE:-/dev/null}"
    # wait_for throws its command's output away. Run that command once more to see what it
    # says. The result above stands either way; "late" records that it passed this time.
    if [ "${1:-}" = "wait_for" ] && [ $# -ge 3 ]; then
      if _trainer_run "$out" "$trace" "${@:3}"; then late=1; fi
    fi
    if [ "${TRAINER_VERBOSE:-0}" = "1" ]; then
      printf '        cmd (exit %d): %s\n' "$rc" "$*"
      [ -s "$out" ] && head -n 12 "$out" | sed 's/^/        | /'
    fi
    printf '%s %s %s %s %s %s\n' "${idx:-0}" "$rc" "$late" \
      "$(printf '%s' "$*" | head -c 2000 | _trainer_b64)" \
      "$(head -c 3000 "$out" | _trainer_b64)" \
      "$(tail -n 60 "$trace" | tail -c 4000 | _trainer_b64)" >>"$TRAINER_DETAILS_FILE"
  fi
  rm -f "$out" "$trace"
}
