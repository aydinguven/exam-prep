#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-monitor-01
DIR=/opt/ckad/obs-monitor-01

fresh_ns $NS
wait_for 30 kubectl -n $NS get serviceaccount default || true

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# thumbnailer and geocoder run a busy loop; the CPU limit throttles each one, so their
# usage sits at the limit (200m against 40m). session-cache and feature-flags hold memory
# by writing zeros into a memory-backed emptyDir (100Mi against 24Mi). mailer idles.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: thumbnailer
  labels:
    app: thumbnailer
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: worker
    image: busybox:1.36
    command: ["sh", "-c", "while true; do :; done"]
    resources:
      requests:
        cpu: 20m
        memory: 8Mi
      limits:
        cpu: 200m
        memory: 32Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: geocoder
  labels:
    app: geocoder
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: worker
    image: busybox:1.36
    command: ["sh", "-c", "while true; do :; done"]
    resources:
      requests:
        cpu: 20m
        memory: 8Mi
      limits:
        cpu: 40m
        memory: 32Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: session-cache
  labels:
    app: session-cache
spec:
  terminationGracePeriodSeconds: 1
  volumes:
  - name: cache
    emptyDir:
      medium: Memory
      sizeLimit: 128Mi
  containers:
  - name: cache
    image: busybox:1.36
    command: ["sh", "-c", "dd if=/dev/zero of=/cache/blob bs=1M count=100 2>/dev/null; while true; do sleep 3600; done"]
    volumeMounts:
    - name: cache
      mountPath: /cache
    resources:
      requests:
        cpu: 10m
        memory: 128Mi
      limits:
        memory: 256Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: feature-flags
  labels:
    app: feature-flags
spec:
  terminationGracePeriodSeconds: 1
  volumes:
  - name: cache
    emptyDir:
      medium: Memory
      sizeLimit: 32Mi
  containers:
  - name: flags
    image: busybox:1.36
    command: ["sh", "-c", "dd if=/dev/zero of=/cache/blob bs=1M count=24 2>/dev/null; while true; do sleep 3600; done"]
    volumeMounts:
    - name: cache
      mountPath: /cache
    resources:
      requests:
        cpu: 10m
        memory: 32Mi
      limits:
        memory: 64Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: mailer
  labels:
    app: mailer
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: mailer
    image: busybox:1.36
    command: ["sh", "-c", "while true; do sleep 3600; done"]
    resources:
      requests:
        cpu: 10m
        memory: 8Mi
YAML

kubectl -n $NS wait --for=condition=Ready pod --all --timeout=180s >/dev/null

echo "Waiting for metrics-server to report the new Pods (up to 4 minutes) ..."
if ! wait_for 240 bash -c "[ \"\$(kubectl -n $NS top pods --no-headers | wc -l)\" -eq 5 ] && [ \"\$(kubectl -n $NS top pods --sort-by=cpu --no-headers | head -n1 | awk '{print \$1}')\" = thumbnailer ] && [ \"\$(kubectl -n $NS top pods --sort-by=memory --no-headers | head -n1 | awk '{print \$1}')\" = session-cache ]"; then
  echo "WARNING: the metrics did not settle. Check metrics-server (kubectl -n kube-system get deploy metrics-server) and look at: kubectl -n $NS top pods" >&2
fi
