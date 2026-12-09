---
id: ts-nodes-05
title: A worker node stopped reporting
domain: troubleshooting
competency: ts-nodes
host: cp1
minutes: 10
difficulty: 2
kind: troubleshoot
snapshot: true
docs:
  - label: Troubleshooting clusters
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/
  - label: Configuring each kubelet in your cluster using kubeadm
    url: https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/kubelet-integration/
---

## Task

Node `w1` shows `NotReady`. On the node, the kubelet service and containerd are both running.

Find out why the node no longer reports to the cluster and fix it on `w1`. The API server on `cp1` is healthy and must not be changed.

Work from `cp1`; you can reach the node with `ssh w1`.

## Hints

### Hint

`systemctl status kubelet` says `active (running)`, so the service is not the problem. What the kubelet is trying to do is in its log: `sudo journalctl -u kubelet -n 30 --no-pager`. Read the address in the repeated error.

### Hint

The kubelet learns where the API server is from its kubeconfig file. `systemctl cat kubelet` shows which file that is (the `--kubeconfig` flag). Compare its `server:` line with `kubectl cluster-info` on `cp1`.

### Hint

Correct the port on the `server:` line of `/etc/kubernetes/kubelet.conf` on `w1`, then `sudo systemctl restart kubelet`. The kubelet reads the file only when it starts.

## Checks

- Node w1 is Ready
- kubelet is active on w1
- The kubelet kubeconfig on w1 points at API server port 6443

## Solution

```bash
kubectl get nodes
kubectl describe node w1 | grep -A8 Conditions     # Ready is Unknown: kubelet stopped posting status
kubectl cluster-info                               # the API server listens on port 6443

ssh w1
sudo systemctl status kubelet                      # active (running)
sudo journalctl -u kubelet -n 20 --no-pager        # dial tcp ...:6433: connect: connection refused
systemctl cat kubelet | grep kubeconfig            # --kubeconfig=/etc/kubernetes/kubelet.conf
sudo grep server: /etc/kubernetes/kubelet.conf     # https://...:6433

sudo sed -i '/server:/ s/:6433/:6443/' /etc/kubernetes/kubelet.conf
sudo systemctl restart kubelet
exit

kubectl get nodes -w
```

Why it works: `/etc/kubernetes/kubelet.conf` is the kubelet's kubeconfig. It holds the API server URL and the client certificate the kubelet logs in with. With the wrong port every request is refused, so the kubelet runs but cannot send heartbeats, and after about a minute the control plane sets the node's `Ready` condition to `Unknown`. Nothing is wrong with the service itself, which is why `systemctl status` looks fine and only the journal shows the cause. The file is read at start-up, so a restart is needed; `daemon-reload` is not, because no systemd unit file changed.
