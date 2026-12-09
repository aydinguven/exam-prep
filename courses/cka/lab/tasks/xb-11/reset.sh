#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/cka/xb-11

# Delete the bootstrap token the user created for the join command.
if [ -f "$DIR/join.sh" ]; then
  tok="$(grep -oE '[a-z0-9]{6}\.[a-z0-9]{16}' "$DIR/join.sh" | head -1)"
  [ -n "$tok" ] && kubectl -n kube-system delete secret "bootstrap-token-${tok%%.*}" --ignore-not-found >/dev/null 2>&1
fi

kubectl delete namespace xb-11 --ignore-not-found --wait=false >/dev/null
rm -rf "$DIR"
