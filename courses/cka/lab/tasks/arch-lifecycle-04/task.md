---
id: arch-lifecycle-04
title: Check and renew a control plane certificate
domain: architecture
competency: arch-lifecycle
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Certificate management with kubeadm
    url: https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-certs/
---

## Task

The security team wants a report on certificate lifetimes, and wants the API server's serving certificate replaced.

On `cp1`:

1. Save the complete output of kubeadm's certificate expiration check to `/opt/cka/arch-lifecycle-04/expiration.txt`.
2. Renew the certificate that kubeadm calls `apiserver` (the file `/etc/kubernetes/pki/apiserver.crt`). Renew **only this one** certificate.

The cluster must keep working.

## Hints

### Hint

Everything is under one command: `kubeadm certs -h`. It has a subcommand to check expiration and one to renew.

### Hint

`sudo kubeadm certs check-expiration` prints the table. `sudo kubeadm certs renew -h` lists the names that can be renewed one by one; `all` is also a name, and not the one you want here.

### Hint

After a renewal, kubeadm tells you to restart the control plane components so they load the new files. For a static Pod that means moving its manifest out of `/etc/kubernetes/manifests`, waiting about 20 seconds, and moving it back.

## Checks

- expiration.txt contains the output of the kubeadm expiration check
- /etc/kubernetes/pki/apiserver.crt was renewed
- The new apiserver.crt is signed by the cluster CA
- The front-proxy-client certificate was not renewed
- The API server answers

## Solution

```bash
sudo kubeadm certs check-expiration | tee /opt/cka/arch-lifecycle-04/expiration.txt

sudo kubeadm certs renew apiserver
sudo kubeadm certs check-expiration | grep -E 'CERTIFICATE|apiserver '    # RESIDUAL TIME is 364d again

# make the API server load the new file: restart its static Pod
sudo mv /etc/kubernetes/manifests/kube-apiserver.yaml /tmp/
sleep 25
sudo mv /tmp/kube-apiserver.yaml /etc/kubernetes/manifests/
kubectl get nodes                      # retry until it answers
```

Why it works: kubeadm keeps the control plane's certificates as files in `/etc/kubernetes/pki` (and inside the kubeconfig files in `/etc/kubernetes`). They are valid for one year. `kubeadm certs renew <name>` writes a new certificate with the same names, signed by the CA key on the node, and resets the year. The running process still holds the old certificate in memory, so the docs tell you to restart the component; a static Pod is restarted by taking its manifest away from the kubelet and giving it back. The old certificate is still valid, so nothing breaks in between. `kubeadm upgrade` renews all of these automatically, which is why clusters that are upgraded regularly never see them expire.
