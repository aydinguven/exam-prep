---
id: xb-04
title: Run an agent on every node, control plane included
domain: workloads
competency: work-selfheal
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: DaemonSet
    url: https://kubernetes.io/docs/concepts/workloads/controllers/daemonset/
  - label: Taints and tolerations
    url: https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/
---

## Task

Create a DaemonSet named `node-agent` in namespace `xb-04`:

- Pod label `app=node-agent`
- one container named `agent`, image `busybox:1.36`, command `sleep 3600`
- resource requests of `50m` CPU and `32Mi` memory
- the host directory `/var/log` mounted read-only in the container at `/host/log`
- a Pod must run on every healthy node of the cluster, including the control plane node `cp1`

Do not change any node (no taint may be removed).

## Hints

### Hint

There is no `kubectl create daemonset`. Generate a Deployment with `kubectl create deployment ... --dry-run=client -o yaml`, change `kind` to `DaemonSet`, and delete the fields a DaemonSet does not have: `replicas`, `strategy` and `status`.

### Hint

`kubectl describe node cp1 | grep Taints` shows why no Pod lands there. A Pod may ignore a taint when its spec has a matching entry under `tolerations` (same `key` and `effect`, `operator: Exists`).

### Hint

The host directory needs a `hostPath` volume under `spec.template.spec.volumes` and a `volumeMounts` entry with `readOnly: true` in the container. Check the result with `kubectl -n xb-04 get pods -o wide`: one Pod per healthy node.

## Checks

- DaemonSet node-agent runs container agent with image busybox:1.36 and Pod label app=node-agent
- A node-agent Pod is Running on the control plane node cp1
- A node-agent Pod is Running on w1
- The container requests 50m CPU and 32Mi memory
- Host directory /var/log is mounted read-only at /host/log

## Solution

```bash
k describe node cp1 | grep Taints     # node-role.kubernetes.io/control-plane:NoSchedule

cat <<'EOF' | k apply -f -
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: node-agent
  namespace: xb-04
spec:
  selector:
    matchLabels:
      app: node-agent
  template:
    metadata:
      labels:
        app: node-agent
    spec:
      tolerations:
        - key: node-role.kubernetes.io/control-plane
          operator: Exists
          effect: NoSchedule
      containers:
        - name: agent
          image: busybox:1.36
          command: ["sleep", "3600"]
          resources:
            requests:
              cpu: 50m
              memory: 32Mi
          volumeMounts:
            - name: varlog
              mountPath: /host/log
              readOnly: true
      volumes:
        - name: varlog
          hostPath:
            path: /var/log
EOF

k -n xb-04 get pods -o wide            # one Pod per healthy node, cp1 included
```

Why it works: a DaemonSet creates one Pod for every node the Pod is allowed on. The control plane node carries the taint `node-role.kubernetes.io/control-plane:NoSchedule`, which keeps out every Pod that does not tolerate it. The toleration says "this Pod accepts that taint", so the DaemonSet also places a Pod on `cp1`. A node that is `NotReady` gets no Pod until it is healthy again, which is why the task says "every healthy node". The `hostPath` volume gives the container the node's own `/var/log`, and `readOnly: true` on the mount stops the container from writing to it.
