#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/ckad/base-kubectl-03

check "api-prod.txt lists exactly the Pods billing, cart and mailer" bash -c "[ \"\$(sed 's#^pod/##' $DIR/api-prod.txt | sort | xargs)\" = 'billing cart mailer' ]"
check "image.txt contains the image of Pod ledger" bash -c "[ \"\$(xargs < $DIR/image.txt)\" = 'redis:7' ]"
check "newest.txt contains the name of the Pod that was created last" bash -c "[ \"\$(sed 's#^pod/##' $DIR/newest.txt | xargs)\" = 'billing' ]"
check "nodes.txt has one line per Pod with the Pod name and its node" bash -c "[ \"\$(awk 'NF{print \$1, \$2}' $DIR/nodes.txt | sort | xargs)\" = 'audit w2 billing w1 cart w1 ledger w1 mailer w2 search w2' ]"
