#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in cp1 w1 w2; do
  on_node "$node" "
    rm -f /etc/falcon-adhoc /etc/falcon-report.txt
    true
  " || true
done
DIR="/home/$LAB_USER/rhce/exam-a"
rm -f "$DIR/falcon-adhoc.sh" "$DIR/falcon.yml"
exit 0
