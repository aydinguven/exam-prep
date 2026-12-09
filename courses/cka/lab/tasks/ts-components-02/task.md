---
id: ts-components-02
title: A Deployment that creates no Pods
domain: troubleshooting
competency: ts-components
host: cp1
minutes: 10
difficulty: 2
kind: troubleshoot
snapshot: true
docs:
  - label: Troubleshooting clusters
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/
  - label: kube-controller-manager reference
    url: https://kubernetes.io/docs/reference/command-line-tools-reference/kube-controller-manager/
---

## Task

The Deployment `web` in namespace `ts-components-02` asks for 2 replicas, but `kubectl -n ts-components-02 get pods` returns nothing: not even Pending Pods exist. `kubectl` itself works normally.

Find the broken cluster component on `cp1` and repair it so that the Deployment gets its 2 running Pods. Do not change the Deployment.

## Hints

### Hint

`kubectl -n ts-components-02 get deploy,rs,pods`. No ReplicaSet has been created. Turning a Deployment into a ReplicaSet and a ReplicaSet into Pods is the work of the controllers, and they all live in one component. Look at `kubectl -n kube-system get pods`.

### Hint

The container starts and exits at once (`CrashLoopBackOff`), so it has something to say: `kubectl -n kube-system logs kube-controller-manager-cp1`. The last line names a file.

### Hint

Compare the `--kubeconfig` flag in `/etc/kubernetes/manifests/kube-controller-manager.yaml` with the files that exist in `/etc/kubernetes/` and with the `hostPath` volume named `kubeconfig` further down in the same manifest. Correct the flag; the kubelet restarts the Pod.

## Checks

- Pod kube-controller-manager-cp1 is Ready
- Deployment web has 2 ready replicas

## Solution

```bash
k -n ts-components-02 get deploy,rs,pods          # deployment 0/2, no ReplicaSet, no Pods

k -n kube-system get pods                         # kube-controller-manager-cp1  CrashLoopBackOff
k -n kube-system logs kube-controller-manager-cp1 | tail -n 5
# ... /etc/kubernetes/kube-controller-manager.conf: no such file or directory

ls /etc/kubernetes/*.conf                         # the file is controller-manager.conf
sudo grep -n kubeconfig /etc/kubernetes/manifests/kube-controller-manager.yaml

sudo vim /etc/kubernetes/manifests/kube-controller-manager.yaml
#   - --kubeconfig=/etc/kubernetes/kube-controller-manager.conf
#   ->
#   - --kubeconfig=/etc/kubernetes/controller-manager.conf

k -n kube-system get pods -w                      # Running again within about a minute
k -n ts-components-02 get deploy,rs,pods
```

Why it works: the kube-controller-manager runs the control loops that make real objects match what you asked for. The Deployment controller creates ReplicaSets and the ReplicaSet controller creates Pods. If it is down, the API server still stores your Deployment, but nothing acts on it, so no Pods ever appear (compare with a dead scheduler, where Pods exist but stay Pending). Its `--kubeconfig` flag pointed at a file that does not exist, so it could not log in to the API server and exited. Because the API server was healthy, `kubectl logs` on the mirror Pod was enough to read the error. After the manifest is corrected the kubelet recreates the Pod; allow some seconds for it to win the leader election before the Pods show up.
