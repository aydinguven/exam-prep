---
id: ts-components-03
title: kubectl gets no answer
domain: troubleshooting
competency: ts-components
host: cp1
minutes: 10
difficulty: 2
kind: troubleshoot
snapshot: true
docs:
  - label: Create static Pods
    url: https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/
  - label: Debugging Kubernetes nodes with crictl
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/
---

## Task

On `cp1` every `kubectl` command fails with `The connection to the server ... was refused`.

A colleague was "making a quick backup" in `/etc/kubernetes` shortly before. Nothing was deleted from the node and no file content was changed.

Bring the cluster API back exactly as it was. Do not write a new manifest and do not run `kubeadm init` or `kubeadm reset`.

## Hints

### Hint

kubectl is only a client of the API server, so without the API server you need tools that work on the node itself. Is the kubelet running (`sudo systemctl status kubelet`)? Which control plane containers does the runtime have (`sudo crictl ps -a`)?

### Hint

`crictl ps -a` shows etcd, the scheduler and the controller manager, but no running `kube-apiserver` container and no fresh attempts to start one (at most a single old `Exited` entry). The kubelet is not even trying to run it. The kubelet only runs static Pods whose manifest is in `/etc/kubernetes/manifests`. Which file is missing there?

### Hint

`sudo ls /etc/kubernetes /etc/kubernetes/manifests`. Move `kube-apiserver.yaml` back into the `manifests` directory and wait up to a minute.

## Checks

- The kube-apiserver manifest is in /etc/kubernetes/manifests
- The API server answers
- Pod kube-apiserver-cp1 is Ready

## Solution

```bash
kubectl get nodes                           # connection refused

sudo systemctl status kubelet               # active (running): the kubelet is fine
sudo crictl ps -a | grep kube               # no running kube-apiserver, and nobody is restarting it
sudo ls /etc/kubernetes/manifests           # etcd, controller-manager, scheduler ... no kube-apiserver.yaml
sudo ls /etc/kubernetes                     # kube-apiserver.yaml is lying here

sudo mv /etc/kubernetes/kube-apiserver.yaml /etc/kubernetes/manifests/

sudo crictl ps | grep kube-apiserver        # appears after some seconds
kubectl get nodes                           # answers again within about a minute
kubectl -n kube-system get pods
```

Why it works: the kubelet watches the directory `/etc/kubernetes/manifests` (the `staticPodPath` in `/var/lib/kubelet/config.yaml`). Every manifest in it is run as a static Pod, and when a file disappears the kubelet stops that Pod. Moving `kube-apiserver.yaml` one directory up therefore shut the API server down cleanly, which is why there was no crashing container and no error in any log: the absence is the clue. Putting the file back is all it takes. The scheduler and controller manager may show a few restarts afterwards, because they exit when they lose contact with the API server; they recover by themselves.
