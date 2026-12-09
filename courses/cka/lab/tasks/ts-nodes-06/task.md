---
id: ts-nodes-06
title: A kubelet that will not start
domain: troubleshooting
competency: ts-nodes
host: cp1
minutes: 14
difficulty: 3
kind: troubleshoot
snapshot: true
docs:
  - label: Configuring each kubelet in your cluster using kubeadm
    url: https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/kubelet-integration/
  - label: Troubleshooting clusters
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/
---

## Task

Someone "tidied up" the kubelet's systemd configuration on `w2`. The node is now `NotReady` and the kubelet service keeps failing to start.

Repair the kubelet on `w2` so that the node becomes `Ready` again. There may be more than one mistake. No file under `/var/lib/kubelet` or `/etc/kubernetes` was changed and the kubelet package is installed correctly, so do not reinstall anything.

Work from `cp1`; you can reach the node with `ssh w2`.

## Hints

### Hint

`sudo systemctl status kubelet` on `w2` shows the state `activating (auto-restart)` and an exit code. `status=203/EXEC` means systemd could not execute the program named in `ExecStart` at all. Find the real location with `which kubelet`.

### Hint

`systemctl cat kubelet` prints the unit and its drop-in file with the path of each as a comment line. The `ExecStart` that counts is the last one, in the drop-in. Edit that file, then run `sudo systemctl daemon-reload` and `sudo systemctl restart kubelet`.

### Hint

After the first fix the kubelet starts but exits again, now with `status=1/FAILURE`. From here its own log explains why: `sudo journalctl -u kubelet -n 20 --no-pager`. Compare the file name in the error with `ls /var/lib/kubelet`.

### Hint

In `10-kubeadm.conf` the binary must be `/usr/bin/kubelet` and `KUBELET_CONFIG_ARGS` must be `--config=/var/lib/kubelet/config.yaml`.

## Checks

- Node w2 is Ready
- kubelet is active on w2
- systemd on w2 has loaded the current kubelet unit files

## Solution

```bash
kubectl get nodes                                  # w2 NotReady
ssh w2

sudo systemctl status kubelet                      # activating (auto-restart), status=203/EXEC
systemctl cat kubelet                              # ExecStart=/usr/local/bin/kubelet ...
which kubelet                                      # /usr/bin/kubelet

# the path of the drop-in is printed by systemctl cat
sudo vim /usr/lib/systemd/system/kubelet.service.d/10-kubeadm.conf
#   ExecStart=/usr/local/bin/kubelet ...   ->   ExecStart=/usr/bin/kubelet ...
sudo systemctl daemon-reload
sudo systemctl restart kubelet

sudo systemctl status kubelet                      # still restarting, now status=1/FAILURE
sudo journalctl -u kubelet -n 20 --no-pager        # failed to load kubelet config file, path: /var/lib/kubelet/config.yml
ls /var/lib/kubelet                                # the file is config.yaml

sudo vim /usr/lib/systemd/system/kubelet.service.d/10-kubeadm.conf
#   --config=/var/lib/kubelet/config.yml   ->   --config=/var/lib/kubelet/config.yaml
sudo systemctl daemon-reload
sudo systemctl restart kubelet
sudo systemctl status kubelet                      # active (running)
exit

kubectl get nodes -w
```

Why it works: on a kubeadm node the kubelet's command line is built in the drop-in `10-kubeadm.conf`, which replaces the `ExecStart` of the base unit. Two things were wrong in it. First the path of the binary: systemd could not execute it, which shows as `203/EXEC`, and the journal holds no kubelet output because the kubelet never ran. Second the `--config` path: the kubelet started, could not read its configuration file and exited, and this time it said so in the journal. Fix what the current error says, then look again; a second fault only becomes visible after the first is gone. systemd reads unit files only on `daemon-reload`, so without it your edit is ignored.
