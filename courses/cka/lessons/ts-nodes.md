---
id: ts-nodes
title: Troubleshoot clusters and nodes
domain: troubleshooting
competency: ts-nodes
order: 1
minutes: 25
---

## The idea

A node is a Linux machine running three things that matter: a **container runtime** (containerd), the **kubelet** (the agent that talks to the API server and starts containers), and **kube-proxy** plus the network plugin (which run as Pods). When a node is `NotReady`, one of those is broken, or the node cannot reach the API server.

The kubelet and containerd are **systemd services on the host**. Kubernetes cannot restart them for you, and `kubectl logs` cannot show their logs. This is the single most useful fact for node troubleshooting: when the node itself is sick, you leave kubectl and use `ssh`, `systemctl` and `journalctl`.

## A routine that works every time

Go from the outside in. Do not guess.

```bash
# 1. Which node, and what does the cluster think is wrong?
kubectl get nodes -o wide
kubectl describe node w2          # read Conditions, Taints, Events
kubectl cluster-info              # is the API server answering, and where?

# 2. Go to the node
ssh w2

# 3. Is the kubelet running? If not, why?
sudo systemctl status kubelet
sudo journalctl -u kubelet -n 50 --no-pager

# 4. Is the runtime running?
sudo systemctl status containerd
sudo crictl ps -a                 # containers as the runtime sees them

# 5. Machine-level problems
df -h                             # full disk
free -m                           # memory
```

How to read `kubectl describe node` conditions:

| Condition | Healthy value | If not |
|---|---|---|
| `Ready` | `True` | `Unknown` means the kubelet stopped reporting (stopped, crashed, or network cut). `False` means the kubelet is running but unhealthy, usually the runtime or CNI. |
| `MemoryPressure` | `False` | Node is short of memory; Pods get evicted. |
| `DiskPressure` | `False` | Disk is nearly full; image pulls fail and Pods get evicted. |
| `PIDPressure` | `False` | Too many processes. |

## The usual causes on the exam

| Symptom in `journalctl -u kubelet` or `systemctl status` | Cause | Fix |
|---|---|---|
| `inactive (dead)` | Service stopped or disabled | `sudo systemctl enable --now kubelet` |
| `failed to load kubelet config file ... no such file` | Wrong path in the kubelet's flags | Fix the path in `/var/lib/kubelet/kubeadm-flags.env` or the drop-in under `/usr/lib/systemd/system/kubelet.service.d/`, then `daemon-reload` and restart |
| `unable to load client CA file` / x509 errors | Wrong certificate path in `/var/lib/kubelet/config.yaml` | Correct the path, restart kubelet |
| `connection refused ... :6443` | Wrong API server address in `/etc/kubernetes/kubelet.conf`, or the API server is down | Fix the `server:` line, or fix the control plane |
| `container runtime is not running` | containerd stopped | `sudo systemctl enable --now containerd` |
| Executable not found | Wrong binary path in the systemd unit | Fix `ExecStart`, `daemon-reload`, restart |

After editing any systemd unit or drop-in file:

```bash
sudo systemctl daemon-reload
sudo systemctl restart kubelet
```

After editing `/var/lib/kubelet/config.yaml` only a restart is needed.

## Where the kubelet's settings live (kubeadm clusters)

```text
/var/lib/kubelet/config.yaml                         main configuration
/var/lib/kubelet/kubeadm-flags.env                   extra flags set by kubeadm
/etc/kubernetes/kubelet.conf                         kubeconfig: how it reaches the API server
/usr/lib/systemd/system/kubelet.service.d/10-kubeadm.conf   systemd drop-in that ties these together
/etc/kubernetes/manifests/                           static Pods (control plane nodes)
```

`systemctl cat kubelet` prints the unit and every drop-in in one go, so you never have to remember the drop-in path.

## Scheduling state is not health

A node can be healthy and still not accept Pods:

```bash
kubectl cordon w1        # mark unschedulable; running Pods stay
kubectl drain w1 --ignore-daemonsets --delete-emptydir-data   # cordon + evict Pods
kubectl uncordon w1      # accept Pods again
```

`kubectl get nodes` shows `Ready,SchedulingDisabled` for a cordoned node. If Pods are `Pending` and a node looks fine, check for this and for taints (`kubectl describe node w1 | grep -i taint`).

## Exam traps

- Fixing the kubelet with `start` but not `enable`. If the task says the fix must persist, use `enable --now`.
- Forgetting `daemon-reload` after changing a unit file; the old unit keeps running.
- Editing files on the wrong host. Check your prompt before every edit, and `exit` back when done.
- Waiting silently. A recovered node takes up to a minute to turn `Ready`; use `kubectl get nodes -w` and move on if time is short.

## Find it in the docs

- [Troubleshooting clusters](https://kubernetes.io/docs/tasks/debug/debug-cluster/)
- [Safely drain a node](https://kubernetes.io/docs/tasks/administer-cluster/safely-drain-node/)
- [Debugging Kubernetes nodes with crictl](https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/)

## Try it

On your lab cluster, look before anything is broken so you know what healthy looks like:

```bash
ssh w1
sudo systemctl status kubelet
systemctl cat kubelet
sudo journalctl -u kubelet -n 20 --no-pager
sudo crictl ps
exit
```

Then do the tasks for this topic.
