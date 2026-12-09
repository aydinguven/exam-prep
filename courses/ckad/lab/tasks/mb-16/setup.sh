#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-16
DIR=/opt/ckad/mb-16

fresh_ns $NS
wait_for 30 kubectl -n $NS get serviceaccount default || true

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# Every run prints the same three lines on stdout, the last one after 8 seconds, and exits
# with code 4. The Pod restarts it again and again (restartPolicy Always).
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: depot-scanner
  labels:
    app: depot-scanner
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: scanner
    image: busybox:1.36
    command: ["sh", "-c"]
    args:
    - |
      echo "depot scanner 2.4 starting"
      echo "scanning dock 12"
      sleep 8
      echo "scan aborted: reader offline, code=DS-509"
      exit 4
YAML

# Broken on purpose: do not wait for the Pod to be ready, only for its first restart.
if ! wait_for 90 bash -c "kubectl -n $NS get pod depot-scanner -o jsonpath='{.status.containerStatuses[0].restartCount}' | grep -q '[1-9]'"; then
  echo "WARNING: the container of Pod depot-scanner has not restarted yet. Look at: kubectl -n $NS get pods" >&2
fi
