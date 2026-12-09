#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-dns-02
OUT=/opt/cka/net-dns-02
DBIP="$(kubectl -n "$NS" get service db -o jsonpath='{.spec.clusterIP}')"
APIIP="$(kubectl -n default get service kubernetes -o jsonpath='{.spec.clusterIP}')"

# dns <namespace> <pod name> <name to look up> <expected ip>: a short-lived Pod resolves the name to that address
DNS='[ -n "$4" ] || exit 1; kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=true >/dev/null 2>&1; kubectl -n "$1" run "$2" --rm -i --restart=Never --image=busybox:1.36 -- sh -c "sleep 2; nslookup $3 2>&1" </dev/null 2>/dev/null | grep -E "(^|[^0-9.])$4(\$|[^0-9.:])"'

check "coredns-backup.yaml holds a copy of the CoreDNS ConfigMap" bash -c 'grep -q "Corefile" "$1" && grep -q "kubernetes cluster.local" "$1"' backup "$OUT/coredns-backup.yaml"
check "Deployment coredns is fully rolled out and available" kubectl -n kube-system rollout status deployment/coredns --timeout=60s
check "A Pod resolves db.legacy.internal to the ClusterIP of Service db" wait_for 6 bash -c "$DNS" dns "$NS" probe-legacy db.legacy.internal "$DBIP"
check "A Pod still resolves kubernetes.default.svc.cluster.local" wait_for 4 bash -c "$DNS" dns "$NS" probe-cluster kubernetes.default.svc.cluster.local "$APIIP"
