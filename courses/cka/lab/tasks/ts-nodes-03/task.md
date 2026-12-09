---
id: ts-nodes-03
title: Take a node out for maintenance and bring it back
domain: troubleshooting
competency: ts-nodes
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Safely drain a node
    url: https://kubernetes.io/docs/tasks/administer-cluster/safely-drain-node/
---

## Task

Node `w1` needs a kernel update. Namespace `ts-nodes-03` has two Deployments, `web` (3 replicas) and `cache` (1 replica), and all their Pods currently run on `w1`.

1. Empty `w1` safely: no Pods may remain on it except those managed by a DaemonSet. The Deployments must not be deleted or edited; their Pods must be recreated on another node.
2. Assume the maintenance is then done (do not actually reboot). Make `w1` accept new Pods again.

When you finish, `web` must have 3 ready replicas, `cache` 1 ready replica, and none of their Pods may be on `w1`.

## Hints

### Hint

One kubectl command marks a node unschedulable and evicts its Pods. `kubectl drain --help` shows it.

### Hint

The first attempt will refuse to continue and tell you why: DaemonSet-managed Pods cannot be evicted, and some Pods use `emptyDir` volumes whose data is lost when they move. Each complaint names the flag that accepts it.

### Hint

`kubectl drain w1 --ignore-daemonsets --delete-emptydir-data`, check with `kubectl get pods -A -o wide --field-selector spec.nodeName=w1`, then `kubectl uncordon w1`.

## Checks

- Node w1 is Ready and schedulable
- No Pod of namespace ts-nodes-03 runs on w1
- Deployment web has 3 ready replicas
- Deployment cache has 1 ready replica

## Solution

```bash
k -n ts-nodes-03 get pods -o wide                 # everything is on w1

k drain w1 --ignore-daemonsets --delete-emptydir-data
k get nodes                                       # w1: Ready,SchedulingDisabled
k get pods -A -o wide --field-selector spec.nodeName=w1   # only DaemonSet Pods are left
k -n ts-nodes-03 get pods -o wide                 # recreated on w2

k uncordon w1
k get nodes
```

Why it works: `drain` first cordons the node (sets `spec.unschedulable`, so the scheduler skips it) and then evicts every Pod. The Deployments notice that their Pods are gone and create replacements, which can only land on `w2`. `--ignore-daemonsets` is needed because DaemonSet Pods would be recreated on the same node at once, so drain leaves them alone. `--delete-emptydir-data` confirms that you accept losing `emptyDir` contents, here the volume of `cache`. `uncordon` only makes the node schedulable again; Pods that moved away do not move back by themselves.
