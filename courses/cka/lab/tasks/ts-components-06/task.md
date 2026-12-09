---
id: ts-components-06
title: Run a static Pod on a worker
domain: troubleshooting
competency: ts-components
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Create static Pods
    url: https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/
---

## Task

A small web server must run on node `w1` even when the control plane is unreachable, in the same way the control plane components run on `cp1`.

Create a static Pod on `w1`:

- manifest file: `/etc/kubernetes/manifests/guard.yaml` on `w1`
- Pod name: `guard`
- namespace: `ts-components-06` (it exists)
- one container with image `nginx:1.27`

When you finish, `kubectl -n ts-components-06 get pods` must show the Pod running on `w1`.

## Hints

### Hint

A static Pod is not created with `kubectl apply`. The kubelet of a node starts it from a manifest file in its static Pod directory. `sudo grep staticPodPath /var/lib/kubelet/config.yaml` on `w1` shows the directory.

### Hint

Do not type the manifest. `kubectl run guard --image=nginx:1.27 -n ts-components-06 --dry-run=client -o yaml` prints it; it only has to end up as a file on `w1`. Make sure `metadata.namespace` is in it.

### Hint

Generate the YAML on `cp1` and pipe it through ssh: `... --dry-run=client -o yaml | ssh w1 "sudo tee /etc/kubernetes/manifests/guard.yaml"`. In the API the Pod appears with the node name appended, as `guard-w1`.

## Checks

- The manifest /etc/kubernetes/manifests/guard.yaml exists on w1
- Pod guard-w1 is Running in namespace ts-components-06
- Pod guard-w1 is a static Pod (a mirror Pod created by the kubelet)
- Pod guard-w1 runs image nginx:1.27

## Solution

```bash
ssh w1 "sudo grep staticPodPath /var/lib/kubelet/config.yaml"     # /etc/kubernetes/manifests

k -n ts-components-06 run guard --image=nginx:1.27 --dry-run=client -o yaml \
  | ssh w1 "sudo tee /etc/kubernetes/manifests/guard.yaml"

k -n ts-components-06 get pods -o wide -w                         # guard-w1, Running on w1
```

The file on `w1` then contains (generated fields that do no harm left out):

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: guard
  namespace: ts-components-06
  labels:
    run: guard
spec:
  containers:
  - name: guard
    image: nginx:1.27
```

Why it works: every kubelet scans its `staticPodPath` directory and runs each manifest it finds there, without asking the API server. That is how the control plane itself starts on `cp1`, and it works on a worker just as well. For each static Pod the kubelet also creates a read-only copy in the API, the mirror Pod, named `<pod-name>-<node-name>`, so that you can see it with kubectl. Deleting the mirror Pod does not stop the container; only removing the file does. `--dry-run=client -o yaml` writes the manifest for you, and piping it into `sudo tee` over ssh puts it on the node as root in one step.
