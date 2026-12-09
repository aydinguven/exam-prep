#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-netpol-01
POLICY=catalog-allow-checkout
GET="wget -q -O /dev/null -T 2 http://catalog"

# probe <namespace> <pod name> <label> <command> <OPEN|BLOCKED> [<NetworkPolicy that must exist>]
# Starts a short-lived busybox Pod with the label and runs the command in it: up to 3 tries, 2 seconds
# each. The Pod exits 0 on the first success (OPEN) and 42 when every try failed (BLOCKED). The Pod is
# always deleted. With a 6th argument, no Pod is started unless that NetworkPolicy exists.
PROBE='r=NO-POLICY; if [ -z "${6:-}" ] || kubectl -n "$1" get networkpolicy "$6" >/dev/null 2>&1; then kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=true --timeout=30s >/dev/null 2>&1; out=$(timeout 90 kubectl -n "$1" run "$2" --rm -i --quiet --restart=Never --image=busybox:1.36 --labels="$3" -- sh -c "sleep 2; for i in 1 2 3; do $4 >/dev/null 2>&1 && exit 0; sleep 1; done; echo BLOCKED; exit 42" </dev/null 2>/dev/null); rc=$?; kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=false >/dev/null 2>&1; case "$rc/$out" in 0/*) r=OPEN ;; 42/* | *BLOCKED*) r=BLOCKED ;; *) r=ERROR ;; esac; fi; [ "$r" = "$5" ]'

check "NetworkPolicy catalog-allow-checkout selects the Pods labelled app=catalog and opens only port 80" bash -c "[ \"\$(kubectl -n $NS get networkpolicy $POLICY -o jsonpath='{.spec.podSelector.matchLabels.app}/{.spec.ingress[*].ports[*].port}')\" = 'catalog/80' ]"
check "A new Pod labelled role=crawler gets no answer from http://catalog" bash -c "$PROBE" probe "$NS" probe-crawler role=crawler "$GET" BLOCKED
check "With the policy in place, a new Pod labelled role=checkout still reaches http://catalog" bash -c "$PROBE" probe "$NS" probe-checkout role=checkout "$GET" OPEN "$POLICY"
