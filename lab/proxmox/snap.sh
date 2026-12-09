#!/usr/bin/env bash
# Snapshots for the three lab VMs, taken and restored together.
# Run as root on the Proxmox host.
#   ./snap.sh save <name>      take a snapshot of cp1, w1 and w2
#   ./snap.sh restore <name>   roll all three back and start them
#   ./snap.sh list             show snapshots
#   ./snap.sh delete <name>    remove a snapshot
set -euo pipefail

# Must match create-lab.sh
VMS="@@ID_CP1@@ @@ID_W1@@ @@ID_W2@@"
# The app's Lab setup wizard records its VM ids in lab.conf.
if [ -f /root/@@CMD@@-lab/lab.conf ]; then
  . /root/@@CMD@@-lab/lab.conf
  VMS="$ID_CP1 $ID_W1 $ID_W2"
fi

usage() { sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }
valid() { [[ "$1" =~ ^[A-Za-z][A-Za-z0-9_-]*$ ]] || { echo "Snapshot names: letters, digits, - and _, starting with a letter." >&2; exit 1; }; }

[ $# -ge 1 ] || usage
case "$1" in
  save)
    [ $# -eq 2 ] || usage
    valid "$2"
    for id in $VMS; do
      echo "Snapshot $2 of VM $id ..."
      qm snapshot "$id" "$2" --description "@@CMD@@-lab $(date -Is)"
    done
    ;;
  restore)
    [ $# -eq 2 ] || usage
    valid "$2"
    for id in $VMS; do
      echo "Rolling VM $id back to $2 ..."
      qm stop "$id" >/dev/null 2>&1 || true
      qm rollback "$id" "$2"
    done
    for id in $VMS; do qm start "$id"; done
    echo "Started. The cluster needs a minute or two before kubectl get nodes shows Ready."
    ;;
  list)
    for id in $VMS; do
      echo "VM $id:"
      qm listsnapshot "$id"
    done
    ;;
  delete)
    [ $# -eq 2 ] || usage
    valid "$2"
    for id in $VMS; do qm delsnapshot "$id" "$2"; done
    ;;
  *) usage ;;
esac
