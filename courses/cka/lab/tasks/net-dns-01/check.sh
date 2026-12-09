#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
OUT=/opt/cka/net-dns-01
FQDN=backend.net-dns-01.svc.cluster.local

# same <file> <namespace> <service>: the file (whitespace ignored) equals the ClusterIP of the Service
SAME='want="$(kubectl -n "$2" get service "$3" -o jsonpath="{.spec.clusterIP}")"; [ -n "$want" ] && [ "$(tr -d "[:space:]" <"$1")" = "$want" ]'
# lookup <file> <namespace> <service> <fqdn>: the file mentions the FQDN and the ClusterIP of the Service
LOOKUP='want="$(kubectl -n "$2" get service "$3" -o jsonpath="{.spec.clusterIP}")"; [ -n "$want" ] && grep -qF -- "$4" "$1" && grep -qE "(^|[^0-9.])${want}(\$|[^0-9.:])" "$1"'

check "fqdn.txt holds the fully qualified DNS name of Service backend" bash -c '[ "$(tr -d "[:space:]" <"$1" | sed "s/\.\$//")" = "$2" ]' fqdn "$OUT/fqdn.txt" "$FQDN"
check "ip.txt holds the IP address the name resolves to" bash -c "$SAME" same "$OUT/ip.txt" net-dns-01 backend
check "dns-server.txt holds the IP address of the cluster DNS Service" bash -c "$SAME" same "$OUT/dns-server.txt" kube-system kube-dns
check "lookup.txt holds a lookup of the fully qualified name with its answer" bash -c "$LOOKUP" lookup "$OUT/lookup.txt" net-dns-01 backend "$FQDN"
