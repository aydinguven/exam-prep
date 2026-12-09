#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-netpol-03
POLICY=worker-egress
# metrics is probed by its cluster IP, so that a missing DNS rule cannot make it look blocked.
METRICS_IP="$(kubectl -n $NS get service metrics -o jsonpath='{.spec.clusterIP}' 2>/dev/null)"

# probe <namespace> <pod name> <label> <command> <OPEN|BLOCKED> [<NetworkPolicy that must exist>]
# Starts a short-lived busybox Pod with the label and runs the command in it: up to 3 tries, 2 seconds
# each. The Pod exits 0 on the first success (OPEN) and 42 when every try failed (BLOCKED). The Pod is
# always deleted. With a 6th argument, no Pod is started unless that NetworkPolicy exists.
PROBE='r=NO-POLICY; if [ -z "${6:-}" ] || kubectl -n "$1" get networkpolicy "$6" >/dev/null 2>&1; then kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=true --timeout=30s >/dev/null 2>&1; out=$(timeout 90 kubectl -n "$1" run "$2" --rm -i --quiet --restart=Never --image=busybox:1.36 --labels="$3" -- sh -c "sleep 2; for i in 1 2 3; do $4 >/dev/null 2>&1 && exit 0; sleep 1; done; echo BLOCKED; exit 42" </dev/null 2>/dev/null); rc=$?; kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=false >/dev/null 2>&1; case "$rc/$out" in 0/*) r=OPEN ;; 42/* | *BLOCKED*) r=BLOCKED ;; *) r=ERROR ;; esac; fi; [ "$r" = "$5" ]'

check "NetworkPolicy worker-egress selects the Pods labelled app=worker and has only the policy type Egress" bash -c "[ \"\$(kubectl -n $NS get networkpolicy $POLICY -o jsonpath='{.spec.podSelector.matchLabels.app}/{.spec.policyTypes[*]}')\" = 'worker/Egress' ]"
check "A new Pod labelled app=worker cannot connect to Service metrics on port 80" bash -c "$PROBE" probe "$NS" probe-metrics app=worker "nc -z -w 2 ${METRICS_IP:-metrics} 80" BLOCKED
check "With worker-egress in place, a new Pod labelled app=worker resolves the name queue and connects to it on port 6379" bash -c "$PROBE" probe "$NS" probe-queue app=worker "timeout 5 nc -z -w 2 queue 6379" OPEN "$POLICY"
