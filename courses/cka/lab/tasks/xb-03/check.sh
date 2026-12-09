#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-03
RUN="timeout 60 kubectl -n $NS run --rm -i --restart=Never --image=busybox:1.36 --labels=app=client"
DEL="kubectl -n $NS delete pod --ignore-not-found --timeout=20s"

check "NetworkPolicy client-egress selects Pods labelled app=client and has policy type Egress" bash -c "[ \"\$(kubectl -n $NS get networkpolicy client-egress -o jsonpath='{.spec.podSelector.matchLabels.app}')\" = 'client' ] && kubectl -n $NS get networkpolicy client-egress -o jsonpath='{.spec.policyTypes[*]}' | grep -qw Egress"
check "The policy allows port 53 over both UDP and TCP" bash -c "kubectl -n $NS get networkpolicy client-egress -o jsonpath='{range .spec.egress[*].ports[*]}{.protocol}/{.port}{\"\\n\"}{end}' | grep -qx 'UDP/53' && kubectl -n $NS get networkpolicy client-egress -o jsonpath='{range .spec.egress[*].ports[*]}{.protocol}/{.port}{\"\\n\"}{end}' | grep -qx 'TCP/53'"
check "With the policy in place a Pod labelled app=client reaches http://api by name" bash -c "kubectl -n $NS get networkpolicy client-egress || exit 1; $DEL xb03-probe-a; $RUN xb03-probe-a -- sh -c 'for i in 1 2 3 4; do wget -qO- -T 3 http://api && exit 0; sleep 1; done; exit 1' </dev/null; rc=\$?; $DEL xb03-probe-a; exit \$rc"
check "A Pod labelled app=client cannot reach Service other" bash -c "$DEL xb03-probe-b; $RUN xb03-probe-b -- sh -c '! wget -qO- -T 3 http://other' </dev/null; rc=\$?; $DEL xb03-probe-b; exit \$rc"
