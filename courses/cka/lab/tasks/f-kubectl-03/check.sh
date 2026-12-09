#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=f-kubectl-03
DIR=/opt/cka/f-kubectl-03

check "by-age.txt lists the four Pod names, oldest first" bash -c "[ \"\$(sed 's#pod/##g' $DIR/by-age.txt | xargs)\" = 'delta alpha charlie bravo' ]"
check "images.txt has one line per Pod with its name and image" bash -c "[ \"\$(awk 'NF{print \$1, \$2}' $DIR/images.txt | sort | xargs)\" = 'alpha busybox:1.36 bravo registry.k8s.io/pause:3.10 charlie nginx:1.27 delta registry.k8s.io/pause:3.10' ]"
check "node.txt contains the node on which Pod charlie runs" bash -c "n=\"\$(kubectl -n $NS get pod charlie -o jsonpath='{.spec.nodeName}')\"; [ -n \"\$n\" ] && [ \"\$(xargs < $DIR/node.txt)\" = \"\$n\" ]"
