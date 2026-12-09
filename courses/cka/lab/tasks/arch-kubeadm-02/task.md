---
id: arch-kubeadm-02
title: Read the cluster's kubeadm configuration
domain: architecture
competency: arch-kubeadm
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: kubeadm config
    url: https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-config/
  - label: Certificate management with kubeadm
    url: https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-certs/
---

## Task

You are taking over this cluster and have to document how it was set up.

Create the file `/opt/cka/arch-kubeadm-02/cluster-info.txt` with exactly these five lines, each in the form `key=value` with no spaces:

- `kubernetesVersion=` the Kubernetes version recorded in the cluster's kubeadm configuration (for example `v1.30.2`)
- `podSubnet=` the Pod network CIDR the cluster was initialised with
- `serviceSubnet=` the Service network CIDR
- `caExpiryYear=` the four-digit year in which the cluster CA certificate expires
- `apiserverExpiryYear=` the four-digit year in which the API server's serving certificate expires

Read the values from the cluster. Do not change any configuration.

## Hints

### Hint

kubeadm stores the configuration it was initialised with in a ConfigMap in the `kube-system` namespace. List the ConfigMaps there and look for the one with kubeadm in its name.

### Hint

`kubectl -n kube-system get cm kubeadm-config -o yaml` shows a `ClusterConfiguration` document with `kubernetesVersion` and a `networking` block.

### Hint

`sudo kubeadm certs check-expiration` lists every certificate kubeadm manages, with the certificate authorities in a second table at the bottom. For one file, `sudo openssl x509 -in /etc/kubernetes/pki/ca.crt -noout -enddate` does the same.

## Checks

- cluster-info.txt has the kubernetesVersion from the kubeadm-config ConfigMap
- cluster-info.txt has the correct podSubnet
- cluster-info.txt has the correct serviceSubnet
- cluster-info.txt has the year the cluster CA expires
- cluster-info.txt has the year the API server certificate expires

## Solution

```bash
k -n kube-system get cm kubeadm-config -o yaml
#   kubernetesVersion: v1.36.7
#   networking:
#     podSubnet: 10.244.0.0/16
#     serviceSubnet: 10.96.0.0/12

sudo kubeadm certs check-expiration
#   apiserver   Dec 05, 2027 ...        <- upper table: certificates, valid 1 year
#   ca          Dec 03, 2036 ...        <- lower table: certificate authorities, valid 10 years

cat > /opt/cka/arch-kubeadm-02/cluster-info.txt <<EOF
kubernetesVersion=v1.36.7
podSubnet=10.244.0.0/16
serviceSubnet=10.96.0.0/12
caExpiryYear=2036
apiserverExpiryYear=2027
EOF
```

Use the values your own cluster shows; the version and the years above are examples.

Why it works: `kubeadm init` uploads its `ClusterConfiguration` to the ConfigMap `kubeadm-config`, and later commands such as `kubeadm upgrade` and `kubeadm join` read it from there. That makes it the authoritative record of the version and the network ranges. Certificates are plain files under `/etc/kubernetes/pki`; kubeadm issues leaf certificates for one year and the CAs for ten, and `kubeadm certs check-expiration` reads the dates straight from those files.
