#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-netpol-05
API="wget -q -O /dev/null -T 2 http://api.svc-netpol-05"

# probe <namespace> <pod name> <label> <command> <OPEN|BLOCKED>
# Starts a short-lived busybox Pod with the label and runs the command in it: up to 3 tries, 2 seconds
# each. The Pod exits 0 on the first success (OPEN) and 42 when every try failed (BLOCKED). The Pod is
# always deleted. No Pod is started unless the NetworkPolicy api-from-partners exists.
PROBE='r=NO-POLICY; if kubectl -n svc-netpol-05 get networkpolicy api-from-partners >/dev/null 2>&1; then kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=true --timeout=30s >/dev/null 2>&1; out=$(timeout 90 kubectl -n "$1" run "$2" --rm -i --quiet --restart=Never --image=busybox:1.36 --labels="$3" -- sh -c "sleep 2; for i in 1 2 3; do $4 >/dev/null 2>&1 && exit 0; sleep 1; done; echo BLOCKED; exit 42" </dev/null 2>/dev/null); rc=$?; kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=false >/dev/null 2>&1; case "$rc/$out" in 0/*) r=OPEN ;; 42/* | *BLOCKED*) r=BLOCKED ;; *) r=ERROR ;; esac; fi; [ "$r" = "$5" ]'

check "NetworkPolicy api-from-partners selects the Pods labelled app=api and has the policy type Ingress" bash -c "[ \"\$(kubectl -n $NS get networkpolicy api-from-partners -o jsonpath='{.spec.podSelector.matchLabels.app}/{.spec.policyTypes[*]}')\" = 'api/Ingress' ]"
check "A new Pod labelled role=client in svc-netpol-05-partners reaches http://api.svc-netpol-05" bash -c "$PROBE" probe svc-netpol-05-partners probe-partner role=client "$API" OPEN
check "A new Pod labelled role=batch in svc-netpol-05-partners gets no answer" bash -c "$PROBE" probe svc-netpol-05-partners probe-batch role=batch "$API" BLOCKED
check "A new Pod labelled role=client in svc-netpol-05-guests gets no answer" bash -c "$PROBE" probe svc-netpol-05-guests probe-guest role=client "$API" BLOCKED
check "A new Pod labelled role=client in svc-netpol-05 gets no answer" bash -c "$PROBE" probe "$NS" probe-local role=client "$API" BLOCKED
