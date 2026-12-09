#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-16
DIR=/opt/ckad/ma-16

fresh_ns $NS
wait_for 30 kubectl -n $NS get serviceaccount default || true

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# dispatch: two containers that each print a fixed set of lines once and then idle.
# packer-1, packer-2, packer-3 (app=packer): each keeps a run counter in an emptyDir, which
# survives container restarts, and exits with an error for its first N runs. After that it
# runs for good, so the restart counts stay fixed at 1, 3 and 0.
# label-printer (app=printer): a decoy outside the label set that ends at 5 restarts.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: dispatch
  labels:
    app: dispatch
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: web
    image: busybox:1.36
    command: ["sh", "-c"]
    args:
    - |
      i=1
      while [ "$i" -le 8 ]; do
        echo "web seq=$i GET /orders/$((500+i)) 200"
        i=$((i+1))
      done
      while true; do sleep 3600; done
  - name: tracker
    image: busybox:1.36
    command: ["sh", "-c"]
    args:
    - |
      i=1
      while [ "$i" -le 10 ]; do
        echo "tracker seq=$i parcel=BK$((7000+i)) status=handed_to_courier"
        i=$((i+1))
      done
      while true; do sleep 3600; done
---
apiVersion: v1
kind: Pod
metadata:
  name: packer-1
  labels:
    app: packer
spec:
  terminationGracePeriodSeconds: 1
  volumes:
  - name: state
    emptyDir: {}
  containers:
  - name: packer
    image: busybox:1.36
    env:
    - name: CRASHES
      value: "1"
    command: ["sh", "-c"]
    args:
    - |
      n=$(cat /state/runs 2>/dev/null || echo 0)
      n=$((n+1))
      echo "$n" > /state/runs
      echo "packer run $n"
      if [ "$n" -le "$CRASHES" ]; then echo "label roll empty, giving up"; exit 1; fi
      while true; do sleep 3600; done
    volumeMounts:
    - name: state
      mountPath: /state
---
apiVersion: v1
kind: Pod
metadata:
  name: packer-2
  labels:
    app: packer
spec:
  terminationGracePeriodSeconds: 1
  volumes:
  - name: state
    emptyDir: {}
  containers:
  - name: packer
    image: busybox:1.36
    env:
    - name: CRASHES
      value: "3"
    command: ["sh", "-c"]
    args:
    - |
      n=$(cat /state/runs 2>/dev/null || echo 0)
      n=$((n+1))
      echo "$n" > /state/runs
      echo "packer run $n"
      if [ "$n" -le "$CRASHES" ]; then echo "label roll empty, giving up"; exit 1; fi
      while true; do sleep 3600; done
    volumeMounts:
    - name: state
      mountPath: /state
---
apiVersion: v1
kind: Pod
metadata:
  name: packer-3
  labels:
    app: packer
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: packer
    image: busybox:1.36
    command: ["sh", "-c", "echo packer run 1; while true; do sleep 3600; done"]
---
apiVersion: v1
kind: Pod
metadata:
  name: label-printer
  labels:
    app: printer
spec:
  terminationGracePeriodSeconds: 1
  volumes:
  - name: state
    emptyDir: {}
  containers:
  - name: printer
    image: busybox:1.36
    env:
    - name: CRASHES
      value: "5"
    command: ["sh", "-c"]
    args:
    - |
      n=$(cat /state/runs 2>/dev/null || echo 0)
      n=$((n+1))
      echo "$n" > /state/runs
      echo "printer run $n"
      if [ "$n" -le "$CRASHES" ]; then echo "printer jammed"; exit 1; fi
      while true; do sleep 3600; done
    volumeMounts:
    - name: state
      mountPath: /state
YAML

kubectl -n $NS wait --for=condition=Ready pod/dispatch pod/packer-3 --timeout=180s >/dev/null
if ! wait_for 30 bash -c "[ \"\$(kubectl -n $NS logs dispatch -c tracker | wc -l)\" -eq 10 ]"; then
  echo "WARNING: container tracker did not write its 10 lines. Look at: kubectl -n $NS logs dispatch -c tracker" >&2
fi

# Broken on purpose for a while: wait for the final restart counts, not for readiness.
# The kubelet waits longer before each restart (about 10s, 20s, 40s), so this takes a minute or two.
echo "Waiting for the packer Pods to reach their restart counts (up to 3 minutes) ..."
if ! wait_for 180 bash -c "[ \"\$(kubectl -n $NS get pod packer-1 packer-2 packer-3 -o jsonpath='{range .items[*]}{.metadata.name}={.status.containerStatuses[0].restartCount}/{.status.containerStatuses[0].ready} {end}' | tr ' ' '\n' | sort | xargs)\" ='packer-1=1/true packer-2=3/true packer-3=0/true' ]"; then
  echo "WARNING: the packer Pods did not reach the restart counts 1, 3 and 0. Look at: kubectl -n $NS get pods" >&2
fi
