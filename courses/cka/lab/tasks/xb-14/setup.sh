#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-14
DIR=/opt/cka/xb-14

fresh_ns $NS
kubectl delete persistentvolume xb-14-pv --ignore-not-found --timeout=60s >/dev/null 2>&1
on_node w1 "rm -rf /opt/cka-data/xb-14"

cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: v1
kind: PersistentVolume
metadata:
  name: xb-14-pv
spec:
  capacity:
    storage: 1Gi
  accessModes:
    - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  storageClassName: ""
  hostPath:
    path: /opt/cka-data/xb-14
    type: DirectoryOrCreate
  nodeAffinity:
    required:
      nodeSelectorTerms:
        - matchExpressions:
            - key: kubernetes.io/hostname
              operator: In
              values:
                - w1
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data
  namespace: xb-14
spec:
  storageClassName: ""
  accessModes:
    - ReadWriteMany
  resources:
    requests:
      storage: 2Gi
EOF

rm -rf "$DIR"
mkdir -p "$DIR"
cat >"$DIR/app.yaml" <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: app
  namespace: xb-14
  labels:
    app: app
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "date >> /data/started.log; sleep 3600"]
      volumeMounts:
        - name: data
          mountPath: /data
  volumes:
    - name: data
      persistentVolumeClaim:
        claimName: data
EOF
chown -R "$LAB_USER": "$DIR"

kubectl apply -f "$DIR/app.yaml" >/dev/null
