---
id: net-pods-01
title: Reach a Pod directly on its IP
domain: networking
competency: net-pods
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Cluster networking
    url: https://kubernetes.io/docs/concepts/cluster-administration/networking/
  - label: Debug running Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/
---

## Task

In namespace `net-pods-01` runs a Pod named `web`. There is no Service in front of it. A colleague says "it does not answer on the port in the manifest".

Collect the following in the directory `/opt/cka/net-pods-01/` (it exists and is writable for you):

1. `web-ip.txt`: the IP address of Pod `web`.
2. `node.txt`: the name of the node the Pod runs on.
3. `port.txt`: the TCP port the web server inside the Pod really listens on.
4. `response.txt`: the page the web server returns, fetched over the Pod network from a temporary Pod using image `busybox:1.36`, directly on the Pod IP.

Do not change Pod `web`.

## Hints

### Hint

`kubectl get pod web -o wide` shows the IP and the node in one line. `-o jsonpath='{.status.podIP}'` prints only the IP, which you can redirect into a file.

### Hint

`containerPort` in a manifest is only documentation. To see what the server really does, look at its configuration: `kubectl describe pod web` shows a ConfigMap mounted into the container. Read it.

### Hint

`kubectl run tmp --rm -i --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://<ip>:<port>` prints the page. Add `> /opt/cka/net-pods-01/response.txt` at the end of the line to save it.

## Checks

- web-ip.txt holds the IP address of Pod web
- node.txt holds the name of the node Pod web runs on
- port.txt holds the port the web server really listens on
- response.txt holds the page served by Pod web

## Solution

```bash
cd /opt/cka/net-pods-01
k -n net-pods-01 get pod web -o wide

k -n net-pods-01 get pod web -o jsonpath='{.status.podIP}' > web-ip.txt
k -n net-pods-01 get pod web -o jsonpath='{.spec.nodeName}' > node.txt

# The manifest says 8080, but that field is informational. Read the real configuration:
k -n net-pods-01 describe pod web | grep -A3 -i configmap
k -n net-pods-01 get configmap web-files -o yaml      # listen 8081
echo 8081 > port.txt

IP=$(cat web-ip.txt)
k -n net-pods-01 run tmp --rm -i --restart=Never --image=busybox:1.36 -- \
  wget -qO- -T 3 http://$IP:8081 > response.txt
cat response.txt
```

Why it works: every Pod has its own IP, and any Pod can reach it directly without a Service, whichever node the two Pods are on. `containerPort: 8080` neither opens nor blocks anything, so the port in the manifest can be wrong while the application works fine on another port. The nginx configuration in the mounted ConfigMap shows `listen 8081`. The temporary Pod tests from inside the Pod network, and `--rm` removes it afterwards. The line `pod "tmp" deleted` that kubectl adds to the file does no harm.
