#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-09
DB="timeout 4 nc -z -w 2 shipment-db 6379"
RATES="wget -q -O /dev/null -T 2 http://rate-card"

# probe <namespace> <pod name> <label> <command> <OPEN|BLOCKED> [<NetworkPolicy that must exist>]
# Starts a short-lived busybox Pod with the label and runs the command in it: up to 3 tries. The Pod
# exits 0 on the first success (OPEN) and 42 when every try failed (BLOCKED). The Pod is always
# deleted. With a 6th argument, no Pod is started unless that NetworkPolicy exists.
PROBE='r=NO-POLICY; if [ -z "${6:-}" ] || kubectl -n "$1" get networkpolicy "$6" >/dev/null 2>&1; then kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=true --timeout=30s >/dev/null 2>&1; out=$(timeout 60 kubectl -n "$1" run "$2" --rm -i --quiet --restart=Never --image=busybox:1.36 --labels="$3" -- sh -c "sleep 2; for i in 1 2 3; do $4 >/dev/null 2>&1 && exit 0; sleep 1; done; echo BLOCKED; exit 42" </dev/null 2>/dev/null); rc=$?; kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=false >/dev/null 2>&1; case "$rc/$out" in 0/*) r=OPEN ;; 42/* | *BLOCKED*) r=BLOCKED ;; *) r=ERROR ;; esac; fi; [ "$r" = "$5" ]'

check "NetworkPolicy default-deny-ingress selects every Pod, has only the policy type Ingress and no rules" bash -c "[ \"\$(kubectl -n $NS get networkpolicy default-deny-ingress -o jsonpath='{.spec.policyTypes[*]}/{.spec.podSelector.matchLabels}{.spec.podSelector.matchExpressions}{.spec.ingress}')\" = 'Ingress/' ]"
check "NetworkPolicy shipment-db-allow-api selects app=shipment-db and admits only app=shipment-api on port 6379" bash -c "[ \"\$(kubectl -n $NS get networkpolicy shipment-db-allow-api -o jsonpath='{.spec.podSelector.matchLabels.app}/{.spec.ingress[*].from[*].podSelector.matchLabels.app}/{.spec.ingress[*].ports[*].port}')\" = 'shipment-db/shipment-api/6379' ]"
check "A new Pod labelled app=label-printer cannot connect to shipment-db on port 6379" bash -c "$PROBE" probe "$NS" probe-printer app=label-printer "$DB" BLOCKED
check "A new Pod labelled app=shipment-api gets no answer from http://rate-card" bash -c "$PROBE" probe "$NS" probe-rates app=shipment-api "$RATES" BLOCKED
check "With default-deny-ingress in place, a new Pod labelled app=shipment-api connects to shipment-db on port 6379" bash -c "$PROBE" probe "$NS" probe-api app=shipment-api "$DB" OPEN default-deny-ingress
