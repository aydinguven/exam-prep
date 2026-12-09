---
id: xb-11
title: Certificate expiry, cluster facts and a join command
domain: architecture
competency: arch-kubeadm
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Certificate management with kubeadm
    url: https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-certs/
  - label: kubeadm token
    url: https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-token/
  - label: kubeadm join
    url: https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-join/
---

## Task

The team is planning maintenance and a new worker node. Collect the following on `cp1`. Do not change the cluster configuration and do not join or reset any node.

1. Save the complete output of the kubeadm command that shows when the cluster's certificates expire to `/opt/cka/xb-11/certs.txt`.
2. Write the Pod subnet (CIDR) that this cluster was initialised with, as stored in the kubeadm cluster configuration, to `/opt/cka/xb-11/pod-subnet.txt`.
3. Create a new bootstrap token that is valid for `8` hours and save the complete `kubeadm join` command a new worker node would run with that token to `/opt/cka/xb-11/join.sh`. Do not run the command.

## Hints

### Hint

All three answers come from `kubeadm` subcommands or from what kubeadm stored in the cluster: `kubeadm certs ...`, the ConfigMap `kubeadm-config` in `kube-system`, and `kubeadm token ...`. Most kubeadm commands need `sudo`. `sudo kubeadm ... > file` works, because the redirect is done by your own shell in a directory you own.

### Hint

`kubeadm certs check-expiration` prints one line per certificate. `kubectl -n kube-system get cm kubeadm-config -o yaml` shows the ClusterConfiguration; look under `networking`.

### Hint

`kubeadm token create --help` lists two flags you need: one sets the lifetime (`--ttl`), the other prints the full join command including the CA certificate hash, so you do not have to compute the hash with openssl.

## Checks

- File certs.txt lists the expiry of the kubeadm-managed certificates
- File pod-subnet.txt holds the Pod subnet from the kubeadm cluster configuration
- File join.sh holds a kubeadm join command with an existing bootstrap token and the correct CA hash
- The bootstrap token in join.sh expires within 8 hours

## Solution

```bash
sudo kubeadm certs check-expiration > /opt/cka/xb-11/certs.txt

k -n kube-system get cm kubeadm-config -o yaml | grep podSubnet
#   podSubnet: 10.244.0.0/16
echo 10.244.0.0/16 > /opt/cka/xb-11/pod-subnet.txt

sudo kubeadm token create --ttl 8h --print-join-command > /opt/cka/xb-11/join.sh
cat /opt/cka/xb-11/join.sh
# kubeadm join <endpoint>:6443 --token <id>.<secret> --discovery-token-ca-cert-hash sha256:<hash>
sudo kubeadm token list                     # the new token with its expiry
```

Why it works: kubeadm creates and tracks the cluster's certificates under `/etc/kubernetes/pki`, and `kubeadm certs check-expiration` reads them and prints the expiry of each. The settings given to `kubeadm init` are stored in the ConfigMap `kubeadm-config`, so `networking.podSubnet` there is the authoritative Pod CIDR. A node joins with a bootstrap token (a short-lived Secret in `kube-system`) and verifies the control plane with the hash of the cluster CA's public key. `kubeadm token create --print-join-command` creates the token and prints the ready-made join command with both values; `--ttl 8h` limits how long the token can be used.
