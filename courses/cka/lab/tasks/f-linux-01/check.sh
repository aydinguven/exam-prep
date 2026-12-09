#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/cka/f-linux-01
TOKEN_FILE=/root/cka-backup/f-linux-01/token

check "kubelet-pid.txt contains the main PID of the kubelet service on w1" bash -c "want=\"\$(on_node w1 'systemctl show kubelet -p MainPID --value')\"; [ -n \"\$want\" ] && [ \"\$want\" != 0 ] && [ \"\$(xargs < $DIR/kubelet-pid.txt)\" = \"\$want\" ]"
check "kube-proxy-id.txt contains the ID of the running kube-proxy container on w1" bash -c "full=\"\$(on_node w1 'crictl -r unix:///run/containerd/containerd.sock ps --name kube-proxy -q' | head -n 1)\"; mine=\"\$(xargs < $DIR/kube-proxy-id.txt)\"; [ -n \"\$full\" ] && [ \"\${#mine}\" -ge 12 ] && [ \"\${full#\"\$mine\"}\" != \"\$full\" ]"
check "ticket.txt contains the ticket code logged by the service cka-f-linux-01 on w1" bash -c "want=\"\$(cat $TOKEN_FILE)\"; [ -n \"\$want\" ] && [ \"\$(xargs < $DIR/ticket.txt)\" = \"\$want\" ]"
