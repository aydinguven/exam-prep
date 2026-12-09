#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-pods-01
OUT=/opt/cka/net-pods-01

# same <file> <kind> <name> <jsonpath>: the file (whitespace ignored) equals the live value
SAME='want="$(kubectl -n net-pods-01 get "$2" "$3" -o jsonpath="$4")"; [ -n "$want" ] && [ "$(tr -d "[:space:]" <"$1")" = "$want" ]'
# token <file>: the file contains the text served by Pod web
TOKEN='want="$(kubectl -n net-pods-01 get configmap web-files -o jsonpath="{.data.index\.html}")"; [ -n "$want" ] && grep -qF -- "$want" "$1"'

check "web-ip.txt holds the IP address of Pod web" bash -c "$SAME" same "$OUT/web-ip.txt" pod web '{.status.podIP}'
check "node.txt holds the name of the node Pod web runs on" bash -c "$SAME" same "$OUT/node.txt" pod web '{.spec.nodeName}'
check "port.txt holds the port the web server really listens on" bash -c '[ "$(tr -d "[:space:]" <"$1")" = "8081" ]' port "$OUT/port.txt"
check "response.txt holds the page served by Pod web" bash -c "$TOKEN" token "$OUT/response.txt"
