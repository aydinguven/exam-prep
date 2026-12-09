---
id: arch-lifecycle-03
title: Upgrade the control plane from v1.36 to v1.37
domain: architecture
competency: arch-lifecycle
host: cp1
minutes: 20
difficulty: 3
kind: build
snapshot: true
docs:
  - label: Upgrading kubeadm clusters
    url: https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/
  - label: Changing the Kubernetes package repository
    url: https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/change-package-repository/
  - label: Upgrading Linux nodes
    url: https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/upgrading-linux-nodes/
---

## Task

The cluster runs Kubernetes v1.36. Upgrade the control plane node `cp1` to **v1.37.3** with kubeadm.

When you finish, on `cp1`:

- `kubeadm`, `kubelet` and `kubectl` are version v1.37.3, and the three packages are on hold again
- the control plane components (API server, controller manager, scheduler) run v1.37.3
- the node is `Ready` and accepts Pods again (not cordoned)

The package repository on `cp1` still points at v1.36. The worker nodes are not part of this task.

This task cannot be reset by a script. Take a Proxmox snapshot of all three VMs before you start, and roll back to it if you want to practise the upgrade again.

## Hints

### Hint

Open "Upgrading kubeadm clusters" in the docs and follow it from the top. The order is fixed: kubeadm first, then `kubeadm upgrade plan` and `apply`, then drain, kubelet and kubectl, restart, uncordon.

### Hint

`apt-cache madison kubeadm` only lists 1.36 versions until the repository file is changed. Edit `/etc/apt/sources.list.d/kubernetes.list`, replace `v1.36` with `v1.37`, and run `sudo apt-get update`.

### Hint

The packages are held so that a normal `apt upgrade` does not touch them. Each install is: `apt-mark unhold`, `apt-get install -y <package>='1.37.3-*'`, `apt-mark hold`.

### Hint

`sudo kubeadm upgrade apply v1.37.3` upgrades the static Pods but not the kubelet. The node only reports v1.37.3 in `kubectl get nodes` after the kubelet package is upgraded and the kubelet restarted.

## Checks

- kubeadm on cp1 is v1.37.3
- kube-apiserver runs image version v1.37.3
- kube-controller-manager and kube-scheduler run image version v1.37.3
- The kubelet on cp1 reports v1.37.3
- kubectl on cp1 is v1.37.3
- kubeadm, kubelet and kubectl are on hold
- Node cp1 is Ready and not cordoned

## Solution

```bash
# 1. Point apt at the v1.37 repository
sudo sed -i 's/v1.36/v1.37/' /etc/apt/sources.list.d/kubernetes.list
sudo apt-get update
apt-cache madison kubeadm | head -3

# 2. Upgrade kubeadm
sudo apt-mark unhold kubeadm && \
sudo apt-get install -y kubeadm='1.37.3-*' && \
sudo apt-mark hold kubeadm
kubeadm version

# 3. Plan and apply
sudo kubeadm upgrade plan
sudo kubeadm upgrade apply v1.37.3          # answer y; ends with "SUCCESS! Your cluster was upgraded to v1.37.3"

# 4. Drain, upgrade kubelet and kubectl, restart, uncordon
kubectl drain cp1 --ignore-daemonsets        # add --delete-emptydir-data if drain asks for it
sudo apt-mark unhold kubelet kubectl && \
sudo apt-get install -y kubelet='1.37.3-*' kubectl='1.37.3-*' && \
sudo apt-mark hold kubelet kubectl
sudo systemctl daemon-reload
sudo systemctl restart kubelet
kubectl uncordon cp1

kubectl get nodes                            # cp1 shows v1.37.3
```

To finish the lab cluster (not checked here), repeat on `w1` and then `w2`:

```bash
ssh w1
sudo sed -i 's/v1.36/v1.37/' /etc/apt/sources.list.d/kubernetes.list
sudo apt-mark unhold kubeadm && sudo apt-get update && \
sudo apt-get install -y kubeadm='1.37.3-*' && sudo apt-mark hold kubeadm
sudo kubeadm upgrade node
exit
kubectl drain w1 --ignore-daemonsets --delete-emptydir-data
ssh w1
sudo apt-mark unhold kubelet kubectl && \
sudo apt-get install -y kubelet='1.37.3-*' kubectl='1.37.3-*' && sudo apt-mark hold kubelet kubectl
sudo systemctl daemon-reload && sudo systemctl restart kubelet
exit
kubectl uncordon w1
```

Why it works: kubeadm is upgraded first because the new kubeadm knows how to build the new control plane. `kubeadm upgrade apply` replaces the static Pod manifests for the API server, controller manager, scheduler and etcd one at a time, renews the certificates, and updates CoreDNS and kube-proxy. It does not touch the kubelet, which is a package on the host: that is the separate apt step, and the `VERSION` column of `kubectl get nodes` shows the kubelet's version, not the control plane's. Draining first means no workload is disturbed when the kubelet restarts. You can only move one minor version at a time.
