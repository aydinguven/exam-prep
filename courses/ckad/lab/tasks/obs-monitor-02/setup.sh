#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-monitor-02
DIR=/opt/ckad/obs-monitor-02

fresh_ns $NS
wait_for 30 kubectl -n $NS get serviceaccount default || true

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# sync-worker fails on its first 3 runs and then stays up, notifier fails once. The run
# counter lives in an emptyDir, which survives container restarts.
# QoS: pricing is Guaranteed, billing is Burstable (two containers, one without limits),
# the others are BestEffort.
# exporter mounts a ConfigMap that does not exist: it stays in ContainerCreating and the
# kubelet reports FailedMount warnings. That one is never ready, on purpose.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: sync-worker
  labels:
    app: sync-worker
spec:
  terminationGracePeriodSeconds: 1
  volumes:
  - name: state
    emptyDir: {}
  containers:
  - name: sync
    image: busybox:1.36
    command: ["sh", "-c"]
    args:
    - |
      n=$(cat /state/runs 2>/dev/null || echo 0)
      n=$((n+1))
      echo "$n" > /state/runs
      echo "sync run $n starting"
      if [ "$n" -le 3 ]; then
        echo "sync run $n failed: upstream not reachable"
        exit 1
      fi
      echo "sync run $n ok"
      while true; do sleep 3600; done
    volumeMounts:
    - name: state
      mountPath: /state
---
apiVersion: v1
kind: Pod
metadata:
  name: notifier
  labels:
    app: notifier
spec:
  terminationGracePeriodSeconds: 1
  volumes:
  - name: state
    emptyDir: {}
  containers:
  - name: notifier
    image: busybox:1.36
    command: ["sh", "-c"]
    args:
    - |
      n=$(cat /state/runs 2>/dev/null || echo 0)
      n=$((n+1))
      echo "$n" > /state/runs
      echo "notifier run $n starting"
      if [ "$n" -le 1 ]; then
        echo "notifier run $n failed: queue not reachable"
        exit 1
      fi
      echo "notifier run $n ok"
      while true; do sleep 3600; done
    volumeMounts:
    - name: state
      mountPath: /state
---
apiVersion: v1
kind: Pod
metadata:
  name: pricing
  labels:
    app: pricing
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: pricing
    image: nginx:1.27
    resources:
      requests:
        cpu: 50m
        memory: 64Mi
      limits:
        cpu: 50m
        memory: 64Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: billing
  labels:
    app: billing
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: app
    image: nginx:1.27
    resources:
      requests:
        cpu: 50m
        memory: 64Mi
      limits:
        cpu: 50m
        memory: 64Mi
  - name: metrics
    image: busybox:1.36
    command: ["sh", "-c", "while true; do sleep 3600; done"]
    resources:
      requests:
        cpu: 10m
        memory: 16Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: exporter
  labels:
    app: exporter
spec:
  terminationGracePeriodSeconds: 1
  volumes:
  - name: settings
    configMap:
      name: exporter-settings
  containers:
  - name: exporter
    image: busybox:1.36
    command: ["sh", "-c", "while true; do sleep 3600; done"]
    volumeMounts:
    - name: settings
      mountPath: /etc/exporter
YAML

kubectl -n $NS wait --for=condition=Ready pod/pricing pod/billing --timeout=180s >/dev/null

echo "Waiting for the restarts and the warning event to show (up to 3 minutes) ..."
if ! wait_for 180 bash -c "[ \"\$(kubectl -n $NS get pod sync-worker -o jsonpath='{.status.containerStatuses[0].restartCount}/{.status.containerStatuses[0].ready}')\" = '3/true' ] && [ \"\$(kubectl -n $NS get pod notifier -o jsonpath='{.status.containerStatuses[0].restartCount}/{.status.containerStatuses[0].ready}')\" = '1/true' ]"; then
  echo "WARNING: sync-worker and notifier did not reach 3 and 1 restarts. Look at: kubectl -n $NS get pods" >&2
fi
if ! wait_for 60 bash -c "kubectl -n $NS get events --field-selector involvedObject.name=exporter,type=Warning -o jsonpath='{.items[*].reason}' | grep -q FailedMount"; then
  echo "WARNING: no FailedMount event for Pod exporter yet. Look at: kubectl -n $NS describe pod exporter" >&2
fi
