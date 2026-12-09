---
id: work-selfheal-02
title: A DaemonSet on every node, control plane included
domain: workloads
competency: work-selfheal
host: cp1
minutes: 8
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

In namespace `work-selfheal-02` create a DaemonSet named `node-agent` with image `nginx:1.27`.

It must run exactly one Pod on every node of the cluster, including the control plane node `cp1`.

Do not change any node: the taint on `cp1` must stay.

## Hints

### Hint

There is no `kubectl create daemonset`. Generate a Deployment with `kubectl create deployment node-agent --image=nginx:1.27 --dry-run=client -o yaml`, change `kind` to `DaemonSet` and delete the fields a DaemonSet does not have: `replicas`, `strategy` and `status`.

### Hint

After creating it, `kubectl -n work-selfheal-02 get ds` shows 2 Pods, not 3. `kubectl describe node cp1 | grep -i taint` shows why: `node-role.kubernetes.io/control-plane:NoSchedule`.

### Hint

Add a toleration to the Pod template (`spec.template.spec.tolerations`) with `key: node-role.kubernetes.io/control-plane`, `operator: Exists`, `effect: NoSchedule`.

## Checks

- DaemonSet node-agent uses image nginx:1.27
- DaemonSet node-agent has one ready Pod for every node in the cluster
- A node-agent Pod is running on cp1
- Node cp1 still has the control-plane NoSchedule taint

## Solution

```bash
k -n work-selfheal-02 create deployment node-agent --image=nginx:1.27 --dry-run=client -o yaml > ds.yaml
vim ds.yaml     # kind: DaemonSet, remove replicas/strategy/status, add tolerations
```

```yaml
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: node-agent
  namespace: work-selfheal-02
  labels:
    app: node-agent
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
      - name: nginx
        image: nginx:1.27
```

```bash
k apply -f ds.yaml
k -n work-selfheal-02 get ds node-agent
k -n work-selfheal-02 get pods -o wide
```

Why it works: a DaemonSet creates one Pod per node that the Pod is allowed to run on. `cp1` carries the taint `node-role.kubernetes.io/control-plane:NoSchedule`, which keeps away every Pod that does not tolerate it. A toleration in the Pod template says "this taint is acceptable", so the DaemonSet now counts `cp1` as eligible and DESIRED goes from 2 to 3. `operator: Exists` matches the taint whatever its value is (this taint has none).
