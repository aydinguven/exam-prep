---
id: xb-01
title: Worker w2 dropped out of the cluster
domain: troubleshooting
competency: ts-nodes
host: cp1
minutes: 8
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Troubleshooting clusters
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/
  - label: Organizing cluster access using kubeconfig files
    url: https://kubernetes.io/docs/concepts/configuration/organize-cluster-access-kubeconfig/
---

## Task

Node `w2` shows `NotReady`.

Find the cause and repair it on the node so that `w2` is `Ready` again and can run Pods.

- Work from `cp1`; reach the node with `ssh w2`.
- Do not remove the node from the cluster and do not run `kubeadm reset` or `kubeadm join`.

## Hints

### Hint

`kubectl describe node w2` shows "Kubelet stopped posting node status". That tells you the kubelet is not reaching the API server. It does not tell you whether the kubelet is stopped or running. Check on the node: `sudo systemctl status kubelet`.

### Hint

The kubelet is running here, so read what it complains about: `sudo journalctl -u kubelet -n 30 --no-pager`. Look at the address and port in the error lines.

### Hint

The kubelet finds the API server through its own kubeconfig, `/etc/kubernetes/kubelet.conf`. Compare its `server:` line with the real API server address (`kubectl cluster-info` on `cp1`). After editing the file, restart the kubelet.

## Checks

- Node w2 is Ready
- Node w2 accepts new Pods: not cordoned, no not-ready or unreachable taint
- The kubelet on w2 points at the correct API server address

## Solution

```bash
kubectl get nodes
kubectl describe node w2 | grep -A8 Conditions
kubectl cluster-info                      # the API server listens on port 6443

ssh w2
sudo systemctl status kubelet             # active (running): the service itself is fine
sudo journalctl -u kubelet -n 20 --no-pager
# ... dial tcp <cp1 address>:6444: connect: connection refused
sudo grep server: /etc/kubernetes/kubelet.conf
sudo sed -i 's/:6444$/:6443/' /etc/kubernetes/kubelet.conf
sudo systemctl restart kubelet
exit

kubectl get nodes -w                      # w2 turns Ready within about a minute
```

Why it works: the kubelet is a client of the API server. Its kubeconfig `/etc/kubernetes/kubelet.conf` holds the server address and the client certificate it uses. With a wrong port every request fails, so no heartbeats arrive and the control plane marks the node `NotReady`, although the service is "active" in systemd. The journal names the exact address the kubelet tries, which points straight at the `server:` line. The kubelet reads the file only at start, so a restart is needed after the edit.
