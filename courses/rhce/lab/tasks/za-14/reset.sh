#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in cp1 w1 w2; do
  on_node "$node" "
    rm -f /etc/egret-hosts /etc/egret-env
    true
  " || true
done
DIR="/home/$LAB_USER/rhce/exam-a"
rm -f "$DIR/egret.yml" "$DIR/templates/egret-hosts.j2" "$DIR/templates/egret-env.j2"
rmdir "$DIR/templates" 2>/dev/null
exit 0
