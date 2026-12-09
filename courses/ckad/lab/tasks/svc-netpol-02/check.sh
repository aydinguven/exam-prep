#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-netpol-02
INVENTORY="wget -q -O /dev/null -T 2 http://inventory:8080"
PRICING="wget -q -O /dev/null -T 2 http://pricing"

# probe <namespace> <pod name> <label> <command> <OPEN|BLOCKED> [<NetworkPolicy that must exist>]
# Starts a short-lived busybox Pod with the label and runs the command in it: up to 3 tries, 2 seconds
# each. The Pod exits 0 on the first success (OPEN) and 42 when every try failed (BLOCKED). The Pod is
# always deleted. With a 6th argument, no Pod is started unless that NetworkPolicy exists.
PROBE='r=NO-POLICY; if [ -z "${6:-}" ] || kubectl -n "$1" get networkpolicy "$6" >/dev/null 2>&1; then kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=true --timeout=30s >/dev/null 2>&1; out=$(timeout 90 kubectl -n "$1" run "$2" --rm -i --quiet --restart=Never --image=busybox:1.36 --labels="$3" -- sh -c "sleep 2; for i in 1 2 3; do $4 >/dev/null 2>&1 && exit 0; sleep 1; done; echo BLOCKED; exit 42" </dev/null 2>/dev/null); rc=$?; kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=false >/dev/null 2>&1; case "$rc/$out" in 0/*) r=OPEN ;; 42/* | *BLOCKED*) r=BLOCKED ;; *) r=ERROR ;; esac; fi; [ "$r" = "$5" ]'

check "NetworkPolicy default-deny-ingress selects every Pod, has only the policy type Ingress and no rules" bash -c "[ \"\$(kubectl -n $NS get networkpolicy default-deny-ingress -o jsonpath='{.spec.policyTypes[*]}/{.spec.podSelector.matchLabels}{.spec.podSelector.matchExpressions}{.spec.ingress}')\" = 'Ingress/' ]"
check "NetworkPolicy inventory-allow-gateway selects the Pods labelled app=inventory" bash -c "[ \"\$(kubectl -n $NS get networkpolicy inventory-allow-gateway -o jsonpath='{.spec.podSelector.matchLabels.app}')\" = 'inventory' ]"
check "A new Pod labelled app=gateway gets no answer from http://pricing" bash -c "$PROBE" probe "$NS" probe-pricing app=gateway "$PRICING" BLOCKED
check "A new Pod that is not labelled app=gateway gets no answer from http://inventory:8080" bash -c "$PROBE" probe "$NS" probe-stranger app=stranger "$INVENTORY" BLOCKED
check "With default-deny-ingress in place, a new Pod labelled app=gateway still reaches http://inventory:8080" bash -c "$PROBE" probe "$NS" probe-gateway app=gateway "$INVENTORY" OPEN default-deny-ingress
