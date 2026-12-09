---
id: ts-nodes-01
title: A worker node is NotReady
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
---

## Task

Node `w2` has stopped reporting to the cluster and shows `NotReady`.

Find out why, fix it on the node, and make sure the fix survives a reboot of `w2`.

Work from `cp1`; you can reach the node with `ssh w2`.

## Hints

### Hint

Start wide, then go narrow: `kubectl get nodes`, then `kubectl describe node w2` and read the **Conditions** block. "Kubelet stopped posting node status" means the kubelet itself is not talking to the API server.

### Hint

The kubelet is a systemd service, not a Pod. On the node: `sudo systemctl status kubelet` and `sudo journalctl -u kubelet -n 30`.

### Hint

A service can be stopped *and* disabled. `systemctl enable --now kubelet` starts it and makes it start at boot.

## Checks

- Node w2 is Ready
- kubelet is active on w2
- kubelet is enabled at boot on w2

## Solution

```bash
kubectl get nodes
kubectl describe node w2 | grep -A8 Conditions

ssh w2
sudo systemctl status kubelet        # inactive (dead), disabled
sudo systemctl enable --now kubelet
exit

kubectl get nodes -w                 # w2 returns to Ready within about a minute
```

Why it works: the kubelet is the node agent that registers the node and sends heartbeats. If it is not running, the control plane marks the node `NotReady` after about 40 seconds. Nothing inside Kubernetes can restart it, because it runs under systemd on the host. `enable` matters because the task asks for the fix to survive a reboot; `start` alone would pass until the next restart.
