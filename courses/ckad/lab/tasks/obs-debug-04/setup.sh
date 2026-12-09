#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-debug-04
DIR=/opt/ckad/obs-debug-04

fresh_ns $NS
rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# A new value on every setup. It reaches the container as an argument of PID 1.
SESSION="s-$(head -c 6 /dev/urandom | od -An -tx1 | tr -d '[:space:]')"
kubectl -n $NS create secret generic ledger-session --from-literal=id="$SESSION" >/dev/null

# The pause image has no shell and no tools; /pause ignores arguments it does not know.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: ledger
  labels:
    app: ledger
spec:
  containers:
  - name: app
    image: registry.k8s.io/pause:3.10
    command: ["/pause"]
    args: ["--session=$(SESSION_ID)"]
    env:
    - name: SESSION_ID
      valueFrom:
        secretKeyRef:
          name: ledger-session
          key: id
YAML
kubectl -n $NS wait --for=condition=Ready pod/ledger --timeout=180s

chown -R "$LAB_USER": "$DIR"
# Written after the chown so that it stays root-owned. The check uses it to see that the Pod was not recreated.
kubectl -n $NS get pod ledger -o jsonpath='{.metadata.uid}' >"$DIR/.pod-uid"
chmod 600 "$DIR/.pod-uid"
