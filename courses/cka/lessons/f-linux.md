---
id: f-linux
title: Linux admin basics for nodes
domain: foundations
competency: f-linux
order: 5
minutes: 25
---

## The idea

A Kubernetes node is an ordinary Linux machine. The kubelet and containerd are ordinary Linux services, their settings are ordinary files, and when they break, `kubectl` cannot help you: the fix happens on the node with standard Linux tools. Roughly a third of the exam (troubleshooting, installing and upgrading clusters, etcd backup) is done this way.

You need a small, fixed toolkit: get onto the node as root, ask **systemd** whether a service runs, read its log with **journalctl**, look at containers with **crictl**, and know the handful of directories where Kubernetes keeps its files.

## Getting onto a node and becoming root

```bash
ssh w1            # from cp1; the prompt changes to ubuntu@w1
sudo -i           # become root with root's environment; the prompt ends in #
exit              # leave root
exit              # leave w1, back on cp1
```

`sudo <command>` runs one command as root. `sudo -i` opens a root shell, which is quicker when every command needs root. **Look at the prompt before every command.** The most expensive exam mistake is editing the right file on the wrong machine.

Editing a file owned by root: `sudo vim /path/to/file`. Shell redirection is done by your own shell, not by sudo, so `sudo echo x > /etc/file` fails with "Permission denied". Use `echo x | sudo tee /etc/file`, or work in `sudo -i`.

## systemctl: is the service running?

**systemd** is the program that starts and supervises services on Ubuntu. A service is described by a **unit file**; `systemctl` is the command to control it.

| Command | Effect |
|---|---|
| `systemctl status kubelet` | Running or not, since when, main PID, last log lines. `q` to leave |
| `systemctl start` / `stop` / `restart kubelet` | Change it now |
| `systemctl enable kubelet` | Start it at every boot (does not start it now) |
| `systemctl enable --now kubelet` | Both: start now and at boot |
| `systemctl is-active kubelet`, `is-enabled kubelet` | One-word answers |
| `systemctl cat kubelet` | Print the unit file and all its drop-in files, with their paths |
| `systemctl daemon-reload` | Re-read unit files. Required after editing one, before `restart` |
| `systemctl list-units --type=service --state=failed` | What is broken on this machine |

How to read the `Active:` line of `status`:

| You see | Meaning |
|---|---|
| `active (running)` | Fine |
| `inactive (dead)` | Stopped. Check `Loaded:` on the line above: `disabled` means it will not start at boot either |
| `activating (auto-restart)` | It starts, crashes and is restarted in a loop. The reason is in the log |
| `failed` | It crashed and systemd gave up |

## journalctl: why is it not running?

Services under systemd write their logs to the **journal**.

```bash
sudo journalctl -u kubelet -n 50 --no-pager     # last 50 lines of one unit, printed straight to the terminal
sudo journalctl -u kubelet -f                   # follow live; Ctrl-c to stop
sudo journalctl -u kubelet --since "10 min ago" --no-pager
sudo journalctl -u containerd --since "09:30" --no-pager | grep -i error
```

Without `--no-pager` the output opens in `less` and long lines are cut off at the screen edge; with it, lines wrap and you can pipe to `grep`. For a crash-looping kubelet the useful line is usually the last one containing `err=` or `failed`.

## Processes, ports, disk and memory

```bash
ps aux | grep kubelet          # is the process there, and with which flags?
sudo ss -tlnp                  # listening TCP ports and the process behind each
ip -brief addr                 # this machine's IP addresses
ip route                       # routing table
curl -k https://localhost:6443/livez     # ask the API server directly (on cp1): prints ok
curl http://localhost:10248/healthz      # ask the kubelet directly (any node): prints ok
df -h                          # disk space per filesystem
free -m                        # memory in MB
```

Ports worth recognising in `ss` output: 6443 API server, 2379 and 2380 etcd, 10250 kubelet, 10257 controller-manager, 10259 scheduler.

## File permissions in one minute

```text
-rw------- 1 root root 5652 Dec  1 10:00 /etc/kubernetes/admin.conf
 |  |  |     |    |
 |  |  |     |    +-- group
 |  |  |     +------- owner
 |  |  +------------- others: no access
 |  +---------------- group: no access
 +------------------- owner: read and write
```

`r`, `w`, `x` are read, write and execute, given three times: for the owner, the group and everyone else. As numbers, r=4, w=2, x=1, so `600` is `rw-------` and `644` is `rw-r--r--`. `chmod 600 file` sets permissions, `chown user:group file` sets the owner. "Permission denied" on a file under `/etc/kubernetes` simply means you forgot `sudo`.

## crictl: containers without kubectl

`crictl` talks to containerd directly. It works when the API server is down, which is exactly when you need it, because the API server itself is a container.

```bash
sudo crictl ps                  # running containers
sudo crictl ps -a               # also exited ones: look here for a crashed control plane component
sudo crictl pods                # Pod sandboxes
sudo crictl logs <container-id> # like kubectl logs; add --tail=20
sudo crictl inspect <container-id>
sudo crictl images
sudo crictl ps --name kube-apiserver
```

A container ID can be shortened to its first few characters. If crictl complains about endpoints, its config is `/etc/crictl.yaml`, which should point at `unix:///run/containerd/containerd.sock`.

## Where Kubernetes keeps things on a node

```text
/etc/kubernetes/manifests/       static Pod files: API server, etcd, scheduler, controller-manager (cp1)
/etc/kubernetes/pki/             cluster certificates and keys; etcd's are in pki/etcd/ (cp1)
/etc/kubernetes/admin.conf       administrator kubeconfig (cp1)
/etc/kubernetes/kubelet.conf     the kubelet's kubeconfig: how it reaches the API server
/var/lib/kubelet/config.yaml     kubelet configuration
/var/lib/etcd/                   the etcd database (cp1)
/var/log/pods/                   container log files, one directory per Pod
/etc/cni/net.d/                  network plugin configuration
/etc/containerd/config.toml      containerd configuration
```

`/var/log/pods/` is the fallback when both `kubectl logs` and `crictl logs` fail: the files are plain text.

## Installing a specific package version

Cluster upgrades need an exact version of `kubeadm`, `kubelet` and `kubectl`, and the packages are **held** so that a routine update does not upgrade them by accident.

```bash
sudo apt-get update                              # refresh the package lists
apt-cache madison kubeadm                        # which versions are available
sudo apt-mark unhold kubeadm                     # release the hold
sudo apt-get install -y kubeadm=1.37.3-1.1       # install exactly this version
sudo apt-mark hold kubeadm                       # pin it again
apt-mark showhold                                # list held packages
```

The version string is the one `apt-cache madison` prints, including the `-1.1` suffix.

## Exam traps

- `start` without `enable`: the service is gone again after a reboot. Use `enable --now`.
- Editing a unit file and restarting without `daemon-reload`: systemd still runs the old definition.
- Reading `journalctl` output in the pager and missing the end of a long line. Add `--no-pager`.
- Forgetting `sudo` with crictl and misreading the permission error as a broken runtime.
- Staying on a node after the task. Type `exit` until the prompt shows the host the next task names.
- Searching for kubelet logs with `kubectl logs`. The kubelet is not a Pod.

## Find it in the docs

- [Debugging Kubernetes nodes with crictl](https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/)
- [Troubleshooting clusters](https://kubernetes.io/docs/tasks/debug/debug-cluster/)
- [Installing kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/)
- [Upgrading kubeadm clusters](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/)

## Try it

Everything here only reads. Run it on `cp1` first, then again after `ssh w1`, and notice what differs.

```bash
systemctl status kubelet --no-pager
systemctl is-enabled kubelet containerd
systemctl cat kubelet
sudo journalctl -u kubelet -n 10 --no-pager
sudo journalctl -u containerd --since "1 hour ago" --no-pager | tail -n 5

sudo ss -tlnp | grep -E 'kube|etcd|containerd'
curl http://localhost:10248/healthz; echo
df -h /
free -m

sudo crictl ps
sudo crictl pods
sudo crictl images

sudo ls -l /etc/kubernetes /etc/kubernetes/manifests /var/lib/kubelet /etc/cni/net.d
sudo ls /var/log/pods
apt-mark showhold
```

Then do the Linux task.
