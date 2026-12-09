---
id: xb-15
title: A PriorityClass and a static Pod on a worker
domain: architecture
competency: arch-kubeadm
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Create static Pods
    url: https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/
  - label: Pod priority and preemption
    url: https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/
---

## Task

1. Create a PriorityClass `xb-15-critical` with value `1000000` and preemption policy `Never`. It must not be the global default.
2. On node `w1`, create a static Pod with the manifest file `/etc/kubernetes/manifests/xb-15-web.yaml`:
   - Pod name `web`, namespace `xb-15` (the namespace exists)
   - one container named `web`, image `nginx:1.27`
   - PriorityClass `xb-15-critical`

When you finish, `kubectl -n xb-15 get pods` must show the Pod `web-w1` as `Running`.

`kubectl` is configured on `cp1`; reach the node with `ssh w1`.

## Hints

### Hint

A static Pod is not created through the API server. The kubelet on a node watches a directory (`staticPodPath` in `/var/lib/kubelet/config.yaml`, here `/etc/kubernetes/manifests`) and runs every Pod manifest it finds there. It then shows the Pod in the API as a read-only "mirror Pod" named `<pod-name>-<node-name>`.

### Hint

Generate the manifest on `cp1` and move it over: `kubectl run web -n xb-15 --image=nginx:1.27 --dry-run=client -o yaml > web.yaml`, add `priorityClassName` under `spec`, then `scp web.yaml w1:` and on `w1` `sudo cp web.yaml /etc/kubernetes/manifests/xb-15-web.yaml`. Make sure `metadata.namespace` is in the file.

### Hint

`kubectl create priorityclass xb-15-critical --value=1000000 --preemption-policy=Never` creates the class. Create it before the manifest lands on the node, otherwise the kubelet cannot register the mirror Pod until the class exists.

## Checks

- PriorityClass xb-15-critical has value 1000000, preemption policy Never and is not the global default
- Pod web-w1 is Running on w1 in namespace xb-15 with image nginx:1.27
- The Pod is a static Pod defined in /etc/kubernetes/manifests/xb-15-web.yaml on w1
- The Pod uses PriorityClass xb-15-critical and got priority 1000000

## Solution

```bash
# on cp1
k create priorityclass xb-15-critical --value=1000000 --preemption-policy=Never

k run web -n xb-15 --image=nginx:1.27 --dry-run=client -o yaml > web.yaml
vim web.yaml          # add under spec:   priorityClassName: xb-15-critical
scp web.yaml w1:

ssh w1
sudo grep staticPodPath /var/lib/kubelet/config.yaml     # /etc/kubernetes/manifests
sudo cp web.yaml /etc/kubernetes/manifests/xb-15-web.yaml
exit

k -n xb-15 get pods -o wide                               # web-w1   Running   w1
```

The finished manifest:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web
  namespace: xb-15
  labels:
    run: web
spec:
  priorityClassName: xb-15-critical
  containers:
    - name: web
      image: nginx:1.27
```

Why it works: the kubelet starts every manifest in its static Pod directory by itself, without the scheduler and without a controller. That is how the control plane components run on `cp1`, and it works the same on a worker. For each static Pod the kubelet creates a mirror Pod in the API so that it is visible to `kubectl`; the node name is appended to the Pod name, which gives `web-w1`. The mirror Pod cannot be changed or removed with `kubectl`: the file on the node is the source of truth. A PriorityClass maps a name to a number; the Pod refers to it with `priorityClassName`, and the API server fills in the numeric `priority`. `preemptionPolicy: Never` means Pods of this class are placed ahead of lower ones in the scheduling queue but never evict other Pods.
