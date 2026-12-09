#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-debug-04
DIR=/opt/ckad/obs-debug-04

check "Pod ledger is still the Pod that setup created and has an ephemeral container with image busybox:1.36" bash -c "[ \"\$(kubectl -n $NS get pod ledger -o jsonpath='{.metadata.uid}') \$(kubectl -n $NS get pod ledger -o jsonpath='{.spec.ephemeralContainers[*].image}' | tr ' ' '\n' | grep -m1 -x 'busybox:1.36')\" = \"\$(cat $DIR/.pod-uid) busybox:1.36\" ]"
check "That ephemeral container targets container app" bash -c "[ \"\$(kubectl -n $NS get pod ledger -o jsonpath='{.spec.ephemeralContainers[?(@.image==\"busybox:1.36\")].targetContainerName}' | tr ' ' '\n' | grep -m1 -x 'app')\" = 'app' ]"
check "File /opt/ckad/obs-debug-04/session.txt holds the session value from the command line of PID 1" bash -c "a=\$(tr -d '[:space:]' <$DIR/session.txt); [ -n \"\$a\" ] && [ \"\$a\" = \"\$(kubectl -n $NS get secret ledger-session -o jsonpath='{.data.id}' | base64 -d)\" ]"
