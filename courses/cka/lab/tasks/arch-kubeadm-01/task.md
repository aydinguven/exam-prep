---
id: arch-kubeadm-01
title: Prepare a join command for a new worker
domain: architecture
competency: arch-kubeadm
host: cp1
minutes: 5
difficulty: 1
kind: build
snapshot: false
docs:
  - label: kubeadm token
    url: https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-token/
  - label: kubeadm join
    url: https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-join/
---

## Task

A third worker node will be added to the cluster within the next two hours. The token that was printed when the cluster was built has long expired.

On `cp1`, create a **new** bootstrap token that is valid for `2h` and write the complete `kubeadm join` command for a worker node, using that token, into the file `/opt/cka/arch-kubeadm-01/join.sh`.

Do not run the join command anywhere.

## Hints

### Hint

`kubeadm token list` shows existing tokens and when they expire. `kubeadm token create -h` shows what a new token can be given.

### Hint

You do not have to assemble the command by hand. `kubeadm token create` has a flag that prints the whole join command, including the CA certificate hash.

### Hint

kubeadm needs the admin kubeconfig, so run it with `sudo`. Redirect the output into the file with `| tee`, or `sudo kubeadm ... > file` (the directory belongs to you, so the redirect works).

## Checks

- join.sh contains a kubeadm join command for the API server on port 6443
- The token in join.sh exists as a bootstrap token in the cluster
- The token expires within 2 hours
- join.sh carries the correct CA certificate hash

## Solution

```bash
sudo kubeadm token create --ttl 2h --print-join-command > /opt/cka/arch-kubeadm-01/join.sh

cat /opt/cka/arch-kubeadm-01/join.sh
# kubeadm join 10.0.0.10:6443 --token abcdef.0123456789abcdef --discovery-token-ca-cert-hash sha256:...

sudo kubeadm token list
```

Why it works: a node joins in two steps. It first has to trust the cluster (the `--discovery-token-ca-cert-hash` is a fingerprint of the cluster CA's public key, so the node knows it is talking to the right API server), and then the cluster has to trust the node (the bootstrap token lets the kubelet ask for its own client certificate). Tokens are short-lived on purpose; the default is 24 hours and `--ttl` changes that. A token is stored as a Secret named `bootstrap-token-<id>` in `kube-system`, and the hash never changes as long as the CA stays the same, so a new join command can be printed at any time.
