---
id: ts-nodes-04
title: Pods stay Pending although the nodes are healthy
domain: troubleshooting
competency: ts-nodes
host: cp1
minutes: 8
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Safely drain a node
    url: https://kubernetes.io/docs/tasks/administer-cluster/safely-drain-node/
  - label: Taints and tolerations
    url: https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/
---

## Task

A colleague finished maintenance on the worker nodes yesterday. Since then the Deployment `web` in namespace `ts-nodes-04` has 3 Pods that stay `Pending`, although every node reports `Ready`.

Make both workers `w1` and `w2` available for ordinary workloads again so that all 3 Pods run.

Do not change the Deployment, and do not change `cp1`: the control plane node must keep its taint.

## Hints

### Hint

Ask the scheduler why: `kubectl -n ts-nodes-04 describe pod <one-of-the-pods>` and read the last lines under Events. The message counts the nodes and gives a reason for each group.

### Hint

Two different things can keep Pods off a healthy node: the node is cordoned (`SchedulingDisabled` in `kubectl get nodes`), or it carries a taint (`kubectl describe node <node> | grep -A3 Taints`). Check both workers; they do not have the same problem.

### Hint

`kubectl uncordon <node>` undoes a cordon. A taint is removed by repeating it with a minus at the end: `kubectl taint node <node> <key>=<value>:<effect>-`.

## Checks

- Node w1 is schedulable
- Node w2 has no maintenance taint
- Node cp1 still has its control-plane taint
- Deployment web has no tolerations
- Deployment web has 3 ready replicas

## Solution

```bash
k -n ts-nodes-04 get pods
k -n ts-nodes-04 describe pod -l app=web | grep -A4 Events
# 0/3 nodes are available: 1 node(s) had untolerated taint(s), 1 node(s) were unschedulable, ...

k get nodes                              # w1 is Ready,SchedulingDisabled
k describe node w2 | grep -A3 Taints     # maintenance=planned:NoSchedule

k uncordon w1
k taint node w2 maintenance=planned:NoSchedule-

k -n ts-nodes-04 get pods -o wide -w
```

Why it works: `Ready` only says the kubelet is healthy. Whether the scheduler may place Pods on a node is decided separately. A cordoned node has `spec.unschedulable: true` and is skipped. A `NoSchedule` taint keeps away every Pod that has no matching toleration. `w1` was cordoned and `w2` still carried a taint left over from the maintenance, and `cp1` always has the control-plane taint, so no node was left. The scheduler's event on the Pod names each reason, which is why `describe pod` is the fastest way in. Adding a toleration to the Deployment would also start the Pods, but the task was to repair the nodes.
