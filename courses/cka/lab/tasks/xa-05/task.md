---
id: xa-05
title: Bring a broken worker node back
domain: troubleshooting
competency: ts-nodes
host: cp1
minutes: 9
difficulty: 3
kind: troubleshoot
snapshot: false
docs:
  - label: Troubleshooting clusters
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/
  - label: Kubelet configuration file
    url: https://kubernetes.io/docs/tasks/administer-cluster/kubelet-config-file/
---

## Task

Node `w2` is `NotReady`. Deployment `node-check` in namespace `xa-05` is pinned to that node and cannot start its Pod.

Find out what is wrong on `w2` and repair it so that:

- the node is `Ready` again and stays that way
- Deployment `node-check` becomes available without being changed

Work from `cp1`; you can reach the node with `ssh w2`. Do not reinstall or rejoin the node.

## Hints

### Hint

`kubectl describe node w2` tells you the kubelet stopped posting status. The kubelet is a systemd service on the node, so the next stop is `ssh w2` and `sudo systemctl status kubelet`.

### Hint

A service that shows `activating (auto-restart)` is starting and dying in a loop. The reason is in its log: `sudo journalctl -u kubelet --no-pager | tail -n 30`. Look for the line that starts with `"command failed"` or contains `failed to run Kubelet`.

### Hint

The kubelet reads `/var/lib/kubelet/config.yaml`. One path in that file points to a file that does not exist. Compare it with what is really in `/etc/kubernetes/pki/`, correct it, then `sudo systemctl restart kubelet`.

## Checks

- Node w2 is Ready
- kubelet on w2 is active and stays up
- Deployment node-check has 1 ready replica on w2

## Solution

```bash
k get nodes
k describe node w2 | grep -A8 Conditions

ssh w2
sudo systemctl status kubelet                       # activating (auto-restart)
sudo journalctl -u kubelet --no-pager | tail -n 30
# ... unable to load client CA file /etc/kubernetes/pki/ca-root.crt: no such file or directory

ls /etc/kubernetes/pki/                             # only ca.crt exists
sudo vim /var/lib/kubelet/config.yaml
#   authentication.x509.clientCAFile: /etc/kubernetes/pki/ca.crt
sudo systemctl restart kubelet
sudo systemctl status kubelet                       # active (running)
exit

k get nodes -w                                      # w2 becomes Ready
k -n xa-05 get deploy node-check
```

Why it works: the kubelet is the agent that registers the node and reports its health. It checks its configuration file at start and exits when the client CA file named there cannot be read. systemd restarts it every ten seconds, it fails again, and the control plane marks the node `NotReady` because no heartbeats arrive. Nothing in Kubernetes can repair that, because the kubelet is a host service and not a Pod. Once the path points at the real certificate the kubelet starts, the node turns `Ready`, the scheduler may place Pods on it again, and the pending `node-check` Pod starts.
