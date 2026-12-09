---
id: des-workloads-03
title: One agent Pod on every worker node
domain: design
competency: des-workloads
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: DaemonSet
    url: https://kubernetes.io/docs/concepts/workloads/controllers/daemonset/
  - label: Resource management for Pods and containers
    url: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
  - label: Taints and tolerations
    url: https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/
---

## Task

A log agent must run exactly once on every node that runs applications, and a node that joins the cluster later must get one automatically.

In namespace `des-workloads-03`, create a DaemonSet named `log-tailer`:

- its Pods carry the label `app=log-tailer`
- one container named `agent` with image `nginx:1.27`
- the container requests `50m` of CPU and `32Mi` of memory (write the values in exactly this form)
- it runs on the worker nodes `w1` and `w2` only. No Pod of it may run on the control plane node `cp1`.

Do not change any node (no labels, no taints).

## Hints

### Hint

There is no `kubectl create daemonset`. A DaemonSet looks almost exactly like a Deployment, so generate one with `kubectl create deployment log-tailer --image=nginx:1.27 --dry-run=client -o yaml` and change it.

### Hint

Change `kind` to `DaemonSet`, and delete the lines a DaemonSet does not know: `replicas`, `strategy` and `status`. Rename the container and add `resources.requests` to it.

### Hint

`cp1` has the taint `node-role.kubernetes.io/control-plane:NoSchedule`. A DaemonSet's Pods are kept off a tainted node unless the Pod template tolerates the taint. The example in the documentation contains a `tolerations` block for exactly this taint: if you copy that example, leave the block out.

## Checks

- DaemonSet log-tailer runs container agent with image nginx:1.27
- Its Pod template has the label app=log-tailer
- Container agent requests 50m CPU and 32Mi memory
- The DaemonSet has one ready Pod for every worker node
- Its Pods run on the worker nodes only, none on cp1

## Solution

```bash
k -n des-workloads-03 create deployment log-tailer --image=nginx:1.27 --dry-run=client -o yaml > ds.yaml
vim ds.yaml
```

The manifest after the edit:

```yaml
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: log-tailer
  labels:
    app: log-tailer
spec:
  selector:
    matchLabels:
      app: log-tailer
  template:
    metadata:
      labels:
        app: log-tailer
    spec:
      containers:
      - name: agent
        image: nginx:1.27
        resources:
          requests:
            cpu: 50m
            memory: 32Mi
```

```bash
k -n des-workloads-03 apply -f ds.yaml
k -n des-workloads-03 rollout status daemonset/log-tailer
k -n des-workloads-03 get daemonset log-tailer          # DESIRED 2, READY 2
k -n des-workloads-03 get pods -o wide                  # one on w1, one on w2
```

Why it works: a DaemonSet has no replica count. Its controller creates one Pod for every node that the Pod is allowed to run on, and does so again when a node is added. The control plane node carries a `NoSchedule` taint, and a Pod without a matching toleration is not placed there, so the plain manifest already gives exactly the two workers: DESIRED is 2, not 3. Adding a toleration for `node-role.kubernetes.io/control-plane` is how an agent that must also cover `cp1` would be written, which is why the documentation example has one and why copying it blindly fails this task. The requests are per Pod, so each node reserves 50m CPU and 32Mi for its agent.
