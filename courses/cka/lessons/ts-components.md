---
id: ts-components
title: Troubleshoot cluster components
domain: troubleshooting
competency: ts-components
order: 2
minutes: 27
---

## The idea

The control plane is four programs on `cp1`: **etcd** (the database), **kube-apiserver** (the only door to etcd, and the thing kubectl talks to), **kube-scheduler** (picks a node for each new Pod) and **kube-controller-manager** (creates and repairs objects, for example the Pods of a Deployment).

On a kubeadm cluster they run as **static Pods**. A static Pod is started by the kubelet of one node straight from a YAML file on that node's disk, without the API server. So there are two layers to check: the kubelet (a systemd service, see the previous lesson) and the manifest files it runs.

## Static Pods and the manifests directory

```bash
sudo ls /etc/kubernetes/manifests
# etcd.yaml  kube-apiserver.yaml  kube-controller-manager.yaml  kube-scheduler.yaml
sudo grep staticPodPath /var/lib/kubelet/config.yaml    # where the kubelet looks
```

Rules that explain most exam tasks:

- The kubelet runs **every** file in that directory whose name does not start with a dot, whatever its extension. A backup copy left there is read as well and fights with the original. Put backups elsewhere, for example `/root`.
- Save a changed file and the kubelet recreates the Pod by itself. Remove the file and the Pod is stopped. Put it back and it starts again. Allow up to a minute.
- For each static Pod the kubelet creates a read-only **mirror Pod** in the API, named `<name>-<node>` (`kube-scheduler-cp1`). `kubectl edit` or `delete` on it changes nothing real. Always edit the file.
- Any node can run static Pods. A manifest in the same directory on `w1` gives you a Pod `<name>-w1`.

A minimal static Pod manifest:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: guard
  namespace: default
spec:
  containers:
  - name: guard
    image: nginx:1.27
```

## Which component is down?

| What you see | Component | Why |
|---|---|---|
| `kubectl`: `connection to the server ... was refused` | kube-apiserver, or etcd behind it | Nothing answers on port 6443. The API server exits when it cannot reach etcd. |
| New Pods stay `Pending`, node `<none>`, no events | kube-scheduler | Nobody assigns a node. |
| Deployment shows `0/3` and no Pods exist; scaling does nothing; deleted Pods are not replaced | kube-controller-manager | Nobody creates the Pods. |
| New Services do not answer on their cluster IP, old ones do | kube-proxy | No forwarding rules are written on the nodes. |
| Names do not resolve inside Pods, IP addresses work | CoreDNS | Cluster DNS is down. |

The API server reports its own health, check by check, etcd included:

```bash
kubectl get --raw='/readyz?verbose'                  # through kubectl
curl -k 'https://localhost:6443/livez?verbose'       # on the control plane node, without kubectl
```

## When kubectl still works

The scheduler, the controller manager and the add-ons can be examined through the API:

```bash
kubectl -n kube-system get pods
kubectl -n kube-system describe pod kube-scheduler-cp1            # Events: image pull errors
kubectl -n kube-system logs kube-controller-manager-cp1           # last words of a crashing container
```

`ErrImagePull` or `ImagePullBackOff` means a wrong image name or tag. `CrashLoopBackOff` means the program starts and exits: read its log, it usually names a bad flag or a missing file. Then fix the manifest:

```bash
sudo cp /etc/kubernetes/manifests/kube-scheduler.yaml /root/      # backup OUTSIDE the directory
sudo vim /etc/kubernetes/manifests/kube-scheduler.yaml
kubectl -n kube-system get pods -w
```

Compare with the other manifests (the image tags match) and with the files that really exist in `/etc/kubernetes`.

## When kubectl does not work

First rule out your own client. kubectl reads `~/.kube/config`, or the file named in `$KUBECONFIG`:

```bash
echo $KUBECONFIG                                                  # set by accident? unset KUBECONFIG
sudo kubectl --kubeconfig /etc/kubernetes/admin.conf get nodes    # the admin file kubeadm wrote
```

If the second command works, the cluster is fine and your kubeconfig is wrong: a wrong server address or port, or a certificate error such as `x509: certificate signed by unknown authority`. Copy the admin file again: `sudo cp /etc/kubernetes/admin.conf ~/.kube/config`, then `sudo chown $(id -u):$(id -g) ~/.kube/config`.

If it fails too, the fault is on the server side. kubectl is only a client of the API server. Without it, use tools that work on the node:

```bash
sudo systemctl status kubelet                  # 1. is the kubelet alive? It starts everything else
sudo journalctl -u kubelet -n 50 --no-pager    #    it also reports manifests it cannot parse
sudo ls /etc/kubernetes/manifests              # 2. is the manifest there at all?
sudo crictl ps -a | grep kube-apiserver        # 3. what does the runtime have? -a includes dead ones
sudo crictl logs <container-id>                # 4. why did it die?
```

How to read `crictl ps -a`:

| Result | Meaning | Next step |
|---|---|---|
| No container for the component | The kubelet is not running it | Manifest missing, moved, or invalid YAML: look in the directory and in the kubelet journal |
| `Exited`, the `ATTEMPT` number grows | It starts and crashes | `crictl logs`: bad flag, wrong port, missing certificate |

The same logs are plain files:

```text
/var/log/pods/<namespace>_<pod>_<uid>/<container>/0.log
/var/log/containers/<pod>_<namespace>_<container>-<id>.log     (links to the files above)
```

If etcd itself is down, the API server crashes too: check `sudo crictl ps -a | grep etcd` and read etcd's log first. A typical API server failure is a wrong `--etcd-servers` address. The log repeats `connection refused` with the port it tried; `etcd.yaml` (`--listen-client-urls`) shows the right one, normally `https://127.0.0.1:2379`.

## Certificates

Components log in to each other with certificates from `/etc/kubernetes/pki`. kubeadm certificates last one year; errors that mention `x509` or `certificate has expired` point here.

```bash
sudo kubeadm certs check-expiration
sudo kubeadm certs renew all        # then restart the control plane static Pods
```

To restart a static Pod, move its manifest out of the directory, wait about 20 seconds and move it back.

## kube-proxy and CoreDNS

These two are **add-ons**: normal workloads in `kube-system`, managed through the API. Repair them with kubectl, not with files on a node.

| Add-on | Runs as | Configuration |
|---|---|---|
| kube-proxy | DaemonSet `kube-proxy`, one Pod per node | ConfigMap `kube-proxy` |
| CoreDNS | Deployment `coredns` behind Service `kube-dns` | ConfigMap `coredns` |

```bash
kubectl -n kube-system get ds kube-proxy
kubectl -n kube-system logs ds/kube-proxy
kubectl -n kube-system edit ds kube-proxy
kubectl -n kube-system rollout restart deploy coredns    # after changing its ConfigMap
kubectl -n kube-system rollout restart ds kube-proxy     # the same for kube-proxy
```

## Exam traps

- Leaving `kube-apiserver.yaml.bak` in the manifests directory. The kubelet reads it too.
- Editing the mirror Pod with kubectl instead of the file.
- Editing again too early. After a manifest change the Pod can need a minute; watch `sudo crictl ps`.
- Using `crictl ps` without `-a` and concluding that nothing is there. Crashed containers only show with `-a`.
- Breaking YAML indentation in a manifest. The kubelet then ignores the file and says so only in `journalctl -u kubelet`.

## Find it in the docs

- [Create static Pods](https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/)
- [Debugging Kubernetes nodes with crictl](https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/)
- [Troubleshooting clusters](https://kubernetes.io/docs/tasks/debug/debug-cluster/)
- [Certificate management with kubeadm](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-certs/)
- [kube-apiserver flags](https://kubernetes.io/docs/reference/command-line-tools-reference/kube-apiserver/)

## Try it

Nothing here changes the cluster:

```bash
sudo ls -l /etc/kubernetes/manifests
sudo grep -n -e image: -e etcd-servers /etc/kubernetes/manifests/kube-apiserver.yaml
kubectl -n kube-system get pods -o wide
sudo crictl ps -a | grep -e kube -e etcd
sudo crictl logs --tail=5 $(sudo crictl ps --name kube-scheduler -q)
sudo kubeadm certs check-expiration
kubectl -n kube-system get ds kube-proxy
```

Then do the tasks for this topic.
