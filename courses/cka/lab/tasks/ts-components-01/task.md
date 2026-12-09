---
id: ts-components-01
title: New Pods are never assigned to a node
domain: troubleshooting
competency: ts-components
host: cp1
minutes: 8
difficulty: 1
kind: troubleshoot
snapshot: true
docs:
  - label: Troubleshooting clusters
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/
  - label: Create static Pods
    url: https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/
---

## Task

The Deployment `web` in namespace `ts-components-01` was created a moment ago. Its 2 Pods stay `Pending` and `kubectl describe pod` shows no events at all. All nodes are `Ready` and schedulable.

Find the broken cluster component on `cp1` and repair it so that the Pods run. Do not change the Deployment or its Pods.

## Hints

### Hint

A Pending Pod with an empty `NODE` column and no events has not been looked at by anyone. Which component assigns Pods to nodes? Look at it: `kubectl -n kube-system get pods`.

### Hint

`kubectl -n kube-system describe pod kube-scheduler-cp1` shows in its events why the container does not start. Compare the image line with the other control plane Pods.

### Hint

Control plane Pods are static Pods. You cannot fix them with `kubectl edit`; change the file `/etc/kubernetes/manifests/kube-scheduler.yaml` on `cp1`. The image tag must look like the one in `kube-apiserver.yaml` in the same directory. The kubelet picks up the change by itself.

## Checks

- Pod kube-scheduler-cp1 is Ready
- Deployment web has 2 ready replicas

## Solution

```bash
k -n ts-components-01 get pods -o wide            # Pending, NODE <none>
k -n ts-components-01 describe pod -l app=web     # Events: <none>

k -n kube-system get pods                         # kube-scheduler-cp1  ErrImagePull / ImagePullBackOff
k -n kube-system describe pod kube-scheduler-cp1 | tail -n 8

sudo grep image: /etc/kubernetes/manifests/*.yaml
# kube-apiserver:v1.xx.y, kube-controller-manager:v1.xx.y, kube-scheduler:1.xx.y  <- the "v" is missing

sudo vim /etc/kubernetes/manifests/kube-scheduler.yaml
#   image: registry.k8s.io/kube-scheduler:1.xx.y  ->  image: registry.k8s.io/kube-scheduler:v1.xx.y

k -n kube-system get pods -w                      # kube-scheduler-cp1 Running within about a minute
k -n ts-components-01 get pods -o wide
```

Why it works: the scheduler is the only component that writes a node name into a new Pod. Without it Pods stay `Pending` with no events, because the events you normally see there (`Scheduled`, `FailedScheduling`) are written by the scheduler. On a kubeadm cluster the scheduler is a static Pod: the kubelet on `cp1` runs whatever is described in `/etc/kubernetes/manifests/kube-scheduler.yaml` and restarts it when the file changes. The image tag in that file did not exist in the registry, so the container could never start. What you see with kubectl is only a read-only mirror of the static Pod, so the repair has to be made in the file.
