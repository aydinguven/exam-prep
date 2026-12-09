---
id: arch-rbac-04
title: Issue a client certificate for a new user
domain: architecture
competency: arch-rbac
host: cp1
minutes: 12
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Issue a certificate for a Kubernetes API client
    url: https://kubernetes.io/docs/tasks/tls/certificate-issue-client-csr/
  - label: Using RBAC authorization
    url: https://kubernetes.io/docs/reference/access-authn-authz/rbac/
---

## Task

A new colleague, user name `jane`, needs access to the cluster. Her private key and an X.509 signing request already exist on `cp1`:

- `/opt/cka/arch-rbac-04/jane.key`
- `/opt/cka/arch-rbac-04/jane.csr` (subject `CN=jane`)

1. Create a CertificateSigningRequest object named `arch-rbac-04-jane` from `jane.csr`. Use the signer `kubernetes.io/kube-apiserver-client` and the usage `client auth`.
2. Approve the request.
3. Save the issued certificate, PEM encoded, as `/opt/cka/arch-rbac-04/jane.crt`.
4. In namespace `arch-rbac-04`, create a Role `pod-reader` that allows `get`, `list` and `watch` on Pods, and a RoleBinding `jane-pod-reader` that grants it to the user `jane`.

## Hints

### Hint

The docs page "Issue a Certificate for a Kubernetes API Client Using A CertificateSigningRequest" has the whole manifest. Copy it and change the name and the `request` field. There is no `kubectl create csr` command.

### Hint

`spec.request` is the content of `jane.csr`, base64 encoded on one line: `base64 -w0 < /opt/cka/arch-rbac-04/jane.csr`.

### Hint

After `kubectl certificate approve`, the signed certificate appears in `.status.certificate`, again base64 encoded: `kubectl get csr arch-rbac-04-jane -o jsonpath='{.status.certificate}' | base64 -d`.

### Hint

For a human user the binding uses `--user=jane`. Kubernetes has no user objects: the name is whatever the certificate's CN says.

## Checks

- CertificateSigningRequest arch-rbac-04-jane uses signer kubernetes.io/kube-apiserver-client
- The request is approved and a certificate was issued
- /opt/cka/arch-rbac-04/jane.crt is a certificate for CN jane signed by the cluster CA
- User jane can get, list and watch Pods in namespace arch-rbac-04
- User jane cannot delete Pods, read Secrets, or list Pods in namespace default
- jane.crt and jane.key authenticate against the API server and can list the Pods

## Solution

```bash
cd /opt/cka/arch-rbac-04

cat <<EOF | kubectl apply -f -
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: arch-rbac-04-jane
spec:
  request: $(base64 -w0 < jane.csr)
  signerName: kubernetes.io/kube-apiserver-client
  usages:
  - client auth
EOF

k get csr                                   # CONDITION: Pending
k certificate approve arch-rbac-04-jane
k get csr arch-rbac-04-jane                 # Approved,Issued

k get csr arch-rbac-04-jane -o jsonpath='{.status.certificate}' | base64 -d > jane.crt
openssl x509 -in jane.crt -noout -subject   # subject=CN = jane

k -n arch-rbac-04 create role pod-reader --verb=get,list,watch --resource=pods
k -n arch-rbac-04 create rolebinding jane-pod-reader --role=pod-reader --user=jane

k auth can-i list pods -n arch-rbac-04 --as=jane      # yes
```

To use the certificate as jane (optional):

```bash
k config set-credentials jane --client-key=jane.key --client-certificate=jane.crt --embed-certs=true
k config set-context jane --cluster=kubernetes --user=jane
k --context jane -n arch-rbac-04 get pods
```

Why it works: the API server trusts any client certificate signed by the cluster CA and takes the user name from the certificate's CN (and groups from O). The CertificateSigningRequest API is the way to get something signed by that CA without touching `ca.key`: you submit the request, someone with approval rights approves it, and the controller manager signs it. The signer `kubernetes.io/kube-apiserver-client` is never approved automatically. A valid certificate only proves who jane is; she can do nothing until RBAC grants her something, which is what the Role and RoleBinding do. Approved requests are removed automatically after about an hour, so save the certificate straight away.
