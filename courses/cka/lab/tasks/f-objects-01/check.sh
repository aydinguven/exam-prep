#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=f-objects-01

# Starts a short-lived busybox Pod that fetches the Service, waits for it to finish, removes it
# and succeeds only if the fetch succeeded.
PROBE='
ns=f-objects-01
kubectl -n "$ns" delete pod cka-probe --ignore-not-found --now
kubectl -n "$ns" run cka-probe --image=busybox:1.36 --restart=Never --command -- sh -c "for i in 1 2 3 4 5 6 7 8; do wget -q -T 3 -O /dev/null http://web-svc:8080 && exit 0; sleep 2; done; exit 1" || exit 1
phase() { kubectl -n "$ns" get pod cka-probe -o jsonpath="{.status.phase}"; }
finished() { phase | grep -Eq "Succeeded|Failed"; }
wait_for 120 finished
result="$(phase)"
kubectl -n "$ns" delete pod cka-probe --ignore-not-found --now
[ "$result" = "Succeeded" ]
'

check "Deployment web runs image nginx:1.27 with 2 ready replicas" bash -c "[ \"\$(kubectl -n $NS get deployment web -o jsonpath='{.spec.template.spec.containers[0].image}')\" = 'nginx:1.27' ] && kubectl -n $NS wait --for=jsonpath='{.status.readyReplicas}'=2 deployment/web --timeout=60s"
check "Service web-svc is of type ClusterIP with port 8080 and target port 80" bash -c "[ \"\$(kubectl -n $NS get service web-svc -o jsonpath='{.spec.type}/{.spec.ports[0].port}/{.spec.ports[0].targetPort}')\" = 'ClusterIP/8080/80' ]"
check "Service web-svc has 2 Pod addresses in its EndpointSlice" bash -c "[ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=web-svc -o jsonpath='{.items[*].endpoints[*].addresses[*]}' | wc -w)\" -eq 2 ]"
check "A busybox client Pod in the namespace gets an answer from http://web-svc:8080" bash -c "$PROBE"
