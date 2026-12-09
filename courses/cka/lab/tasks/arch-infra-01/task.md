---
id: arch-infra-01
title: Make a node meet the kubeadm prerequisites
domain: architecture
competency: arch-infra
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Installing kubeadm
    url: https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/
  - label: Container runtimes, network configuration
    url: https://kubernetes.io/docs/setup/production-environment/container-runtimes/
---

## Task

An audit of worker node `w2` found that it no longer meets the host prerequisites for a kubeadm node. It still works, but it would not survive a reboot or a kubelet restart.

On `w2`, make sure that both of these hold **now and after a reboot**:

1. Swap is off. No swap device or swap file may be active, and nothing in `/etc/fstab` may turn swap on at boot.
2. IPv4 forwarding is on: the kernel parameter `net.ipv4.ip_forward` is `1`, and it is set persistently in the file `/etc/sysctl.d/k8s.conf`.

The node must stay `Ready`. Do not reboot it.

Work from `cp1`; reach the node with `ssh w2`.

## Hints

### Hint

Look first. `swapon --show` (or `cat /proc/swaps`) lists active swap, `grep swap /etc/fstab` shows what is enabled at boot. `sysctl net.ipv4.ip_forward` shows the running value; `grep -r ip_forward /etc/sysctl.conf /etc/sysctl.d/` shows whether anything sets it at boot.

### Hint

`sudo swapoff -a` turns swap off until the next boot. To keep it off, comment out or delete the swap line in `/etc/fstab`.

### Hint

A file in `/etc/sysctl.d/` with the line `net.ipv4.ip_forward = 1` is read at boot. `sudo sysctl --system` loads all such files right away.

## Checks

- No swap is active on w2
- /etc/fstab on w2 has no active swap entry
- net.ipv4.ip_forward is 1 on w2
- /etc/sysctl.d/k8s.conf on w2 sets net.ipv4.ip_forward = 1
- kubelet is active on w2 and the node is Ready

## Solution

```bash
ssh w2

# swap
swapon --show                      # /swap-cka.img is active
grep swap /etc/fstab
sudo swapoff -a
sudo sed -i '/swap/ s/^/#/' /etc/fstab     # comment out every swap line
swapon --show                      # prints nothing

# forwarding
sysctl net.ipv4.ip_forward         # 1 right now, but ...
grep -r ip_forward /etc/sysctl.conf /etc/sysctl.d/     # ... nothing sets it at boot
echo 'net.ipv4.ip_forward = 1' | sudo tee /etc/sysctl.d/k8s.conf
sudo sysctl --system
exit

kubectl get node w2
```

Why it works: the kubelet refuses to start while swap is on (the default `failSwapOn: true`), and it only checks when it starts. That is why the node looked healthy: the kubelet was already running when swap appeared. `swapoff -a` fixes the present, and removing the line from `/etc/fstab` fixes the next boot. Forwarding is the same story in reverse: the running value was still `1`, but nothing would set it after a reboot, and without forwarding the node cannot route packets between Pods and the outside. Kernel parameters set with `sysctl -w` are lost at reboot; files in `/etc/sysctl.d/` are applied at every boot.
