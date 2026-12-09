#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The kubeadm drop-in is found through systemd, so its location does not matter.
# Its path is stored next to the backup for reset.sh.
on_node w2 'B=/root/cka-backup/ts-nodes-06; mkdir -p $B;' \
  'if [ -f $B/10-kubeadm.conf ] && [ -f $B/path ]; then' \
  '  D=$(cat $B/path); cp -p $B/10-kubeadm.conf "$D";' \
  'else' \
  '  D=$(systemctl show -p DropInPaths --value kubelet | tr " " "\n" | grep "10-kubeadm.conf" | head -n 1);' \
  '  [ -n "$D" ] || D=/usr/lib/systemd/system/kubelet.service.d/10-kubeadm.conf;' \
  '  [ -f "$D" ] || { echo "kubelet drop-in 10-kubeadm.conf not found on w2" >&2; exit 1; };' \
  '  cp -p "$D" $B/10-kubeadm.conf; echo "$D" > $B/path;' \
  'fi;' \
  'sed -i -e "s#^ExecStart=/usr/bin/kubelet#ExecStart=/usr/local/bin/kubelet#" -e "s#--config=/var/lib/kubelet/config.yaml#--config=/var/lib/kubelet/config.yml#" "$D";' \
  'grep -q "^ExecStart=/usr/local/bin/kubelet" "$D" && grep -q "config.yml" "$D" || { echo "could not change $D" >&2; exit 1; };' \
  'systemctl daemon-reload; systemctl restart kubelet; true' || exit 1

echo "Waiting for w2 to go NotReady (up to 150s) ..."
wait_for 150 bash -c '[ "$(kubectl get node w2 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" != "True" ]'
