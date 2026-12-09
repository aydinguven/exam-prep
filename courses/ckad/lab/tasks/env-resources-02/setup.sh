#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-resources-02
DIR=/opt/ckad/env-resources-02

fresh_ns $NS
rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# The warmer writes 60 MiB of zeros into a memory-backed emptyDir at /dev/shm. Pages of a
# tmpfs count against the memory cgroup of the container that writes them, and the limit is
# 32Mi, so the kernel kills the container before dd finishes: OOMKilled, then CrashLoopBackOff.
# dd uses 20 MiB blocks: its own 20 MiB buffer is charged too, so the kill comes after about
# 12 MiB of tmpfs data, well before the tmpfs (capped at the Pod's memory limit) is full, and a
# restarted container has room to start before dd truncates the old file. The fixed state
# peaks near 80 MiB. "&&" makes the shell exit if dd is killed on its own.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: report-cache
  labels:
    app: report-cache
spec:
  replicas: 1
  selector:
    matchLabels:
      app: report-cache
  template:
    metadata:
      labels:
        app: report-cache
    spec:
      terminationGracePeriodSeconds: 5
      containers:
      - name: warmer
        image: busybox:1.36
        command: ["sh", "-c"]
        args:
        - dd if=/dev/zero of=/dev/shm/fill bs=20M count=3 && while true; do sleep 3600; done
        resources:
          requests:
            cpu: 20m
            memory: 16Mi
          limits:
            memory: 32Mi
        volumeMounts:
        - name: shm
          mountPath: /dev/shm
      volumes:
      - name: shm
        emptyDir:
          medium: Memory
YAML

# Broken on purpose: do not wait for a rollout. Wait for the fault to show.
echo "Waiting for the fault to show (up to 2 minutes) ..."
if ! wait_for 120 bash -c "kubectl -n $NS get pods -l app=report-cache -o jsonpath='{.items[*].status.containerStatuses[*].lastState.terminated.reason} {.items[*].status.containerStatuses[*].state.terminated.reason}' | grep -q OOMKilled"; then
  echo "WARNING: the container was not OOMKilled within 2 minutes. Look at: kubectl -n $NS describe pod -l app=report-cache" >&2
fi
