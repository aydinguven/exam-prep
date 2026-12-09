---
id: ts-components-04
title: The cluster API is down after a configuration change
domain: troubleshooting
competency: ts-components
host: cp1
minutes: 15
difficulty: 3
kind: troubleshoot
snapshot: true
docs:
  - label: Debugging Kubernetes nodes with crictl
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/
  - label: kube-apiserver reference
    url: https://kubernetes.io/docs/reference/command-line-tools-reference/kube-apiserver/
  - label: Troubleshooting clusters
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/
---

## Task

After a change to the control plane configuration on `cp1`, every `kubectl` command fails with `The connection to the server ... was refused`.

Find out why the API server does not stay up and repair it. etcd is healthy and its configuration must not be changed.

## Hints

### Hint

Without the API server, `kubectl logs` cannot help. Work on the node: `sudo crictl ps -a | grep kube-apiserver` shows whether the kubelet is trying to run it. An `Exited` container with a growing `ATTEMPT` number means it starts and dies.

### Hint

Read what it said before dying: `sudo crictl logs <container-id>` (take the newest ID from `crictl ps -a`), or look at the newest file in `/var/log/pods/kube-system_kube-apiserver-cp1_*/kube-apiserver/`. Look for an address and port that it could not connect to.

### Hint

The API server stores everything in etcd and exits if it cannot reach it. Compare `--etcd-servers` in `/etc/kubernetes/manifests/kube-apiserver.yaml` with `--listen-client-urls` in `/etc/kubernetes/manifests/etcd.yaml`. Fix the port in the API server's manifest and give the kubelet up to a minute or two.

## Checks

- The API server answers
- Pod kube-apiserver-cp1 is Ready
- kube-apiserver is configured with etcd at https://127.0.0.1:2379

## Solution

```bash
kubectl get nodes                                    # connection refused

sudo systemctl status kubelet                        # active (running)
sudo crictl ps -a | grep -e kube-apiserver -e etcd   # etcd Running, kube-apiserver Exited, ATTEMPT grows
sudo crictl logs $(sudo crictl ps -a --name kube-apiserver -q | head -n 1) 2>&1 | tail -n 20
# ... dial tcp 127.0.0.1:2389: connect: connection refused ...

sudo grep listen-client-urls /etc/kubernetes/manifests/etcd.yaml          # etcd listens on 2379
sudo grep etcd-servers /etc/kubernetes/manifests/kube-apiserver.yaml      # --etcd-servers=https://127.0.0.1:2389

sudo sed -i 's#--etcd-servers=https://127.0.0.1:2389#--etcd-servers=https://127.0.0.1:2379#' /etc/kubernetes/manifests/kube-apiserver.yaml

sudo crictl ps | grep kube-apiserver                 # a new container, Running
kubectl get nodes                                    # answers again after a minute or so
```

Why it works: the API server is the only component that talks to etcd, and it cannot serve anything without it, so with a wrong `--etcd-servers` address it starts, fails to connect and exits, again and again. The kubelet keeps restarting it because it is a static Pod. Since kubectl needs the API server, the way in is the container runtime: `crictl ps -a` shows the dead containers and `crictl logs` (or the files under `/var/log/pods`) shows their last words, which name the port nobody listens on. The etcd manifest tells you the right port. After the manifest is saved the kubelet creates a new Pod from it. Give it a minute. If nothing happens, `sudo systemctl restart kubelet` is harmless and makes the kubelet read the manifests again at once.
