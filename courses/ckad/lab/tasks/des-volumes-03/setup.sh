#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-volumes-03

# Pods first, so that a claim left over from a previous run is released quickly.
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
fresh_ns $NS

# The claim is fine. It stays Pending until a Pod uses it (WaitForFirstConsumer), which is normal.
# Broken on purpose: the Pod asks for the claim "upload-data", the claim is called "uploads-data".
# Do not wait for the Pod, it never starts.
kubectl -n $NS create -f - >/dev/null <<'YAML'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: uploads-data
spec:
  storageClassName: local-path
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
---
apiVersion: v1
kind: Pod
metadata:
  name: uploader
  labels:
    app: uploader
spec:
  terminationGracePeriodSeconds: 5
  volumes:
  - name: uploads
    persistentVolumeClaim:
      claimName: upload-data
  containers:
  - name: uploader
    image: busybox:1.36
    command:
    - sh
    - -c
    - touch /srv/uploads/.ready; sleep 3600
    volumeMounts:
    - name: uploads
      mountPath: /srv/uploads
YAML
