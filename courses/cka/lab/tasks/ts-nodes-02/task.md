---
id: ts-nodes-02
title: A worker is NotReady while its kubelet runs
domain: troubleshooting
competency: ts-nodes
host: cp1
minutes: 8
difficulty: 1
kind: troubleshoot
snapshot: false
docs:
  - label: Troubleshooting clusters
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/
  - label: Debugging Kubernetes nodes with crictl
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/
---

## Task

Node `w1` shows `NotReady`, although its kubelet service is running.

Find the cause, fix it on the node, and make sure the fix survives a reboot of `w1`.

Work from `cp1`; you can reach the node with `ssh w1`.

## Hints

### Hint

`kubectl describe node w1` and read the message next to the `Ready` condition. It names the part of the node that the kubelet is unhappy about.

### Hint

On the node, `sudo journalctl -u kubelet -n 30 --no-pager` repeats the same complaint. Try `sudo crictl ps`: if that cannot connect either, the problem is below the kubelet.

### Hint

The container runtime is a systemd service called `containerd`. Look at `sudo systemctl status containerd`, then start it and enable it in one command.

## Checks

- Node w1 is Ready
- containerd is active on w1
- containerd is enabled at boot on w1

## Solution

```bash
kubectl get nodes
kubectl describe node w1 | grep -A8 Conditions   # "container runtime is down" or similar

ssh w1
sudo systemctl status kubelet        # active, but logging runtime errors
sudo journalctl -u kubelet -n 20 --no-pager
sudo crictl ps                       # cannot connect to /run/containerd/containerd.sock
sudo systemctl status containerd     # inactive (dead), disabled
sudo systemctl enable --now containerd
exit

kubectl get nodes -w                 # w1 returns to Ready within about a minute
```

Why it works: the kubelet does not run containers itself. It asks the container runtime (containerd) over a socket. With containerd stopped the kubelet stays alive and keeps reporting, but it reports that the runtime is down, so the node's `Ready` condition turns `False`. containerd is a systemd service on the host, so only `systemctl` can bring it back, and `enable` makes it start again after a reboot.
