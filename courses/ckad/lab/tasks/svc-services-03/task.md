---
id: svc-services-03
title: Open an application to the outside on a fixed node port
domain: networking
competency: svc-services
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Service type NodePort
    url: https://kubernetes.io/docs/concepts/services-networking/service/#type-nodeport
  - label: kubectl expose
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_expose/
---

## Task

In namespace `svc-services-03`, Deployment `storefront` runs 2 nginx Pods that listen on port `80`. A partner outside the cluster must be able to reach the application on every node of the cluster.

Create a Service for it:

- Name: `storefront-ext`
- Type: `NodePort`
- Service port: `8080`, forwarding to port `80` of the container
- Node port: `32103`

When you finish, `curl http://<address of any node>:32103` from `cp1` returns the nginx welcome page. Do not change the Deployment.

## Hints

### Hint

`kubectl expose deployment storefront --type=NodePort ...` creates a NodePort Service, but it picks a random node port. There is no flag for a fixed one.

### Hint

Generate the YAML with `--dry-run=client -o yaml`, add `nodePort: 32103` to the entry under `ports:`, next to `port` and `targetPort`, and apply the file. Changing the field afterwards with `kubectl edit service storefront-ext` works too.

### Hint

`kubectl get nodes -o wide` shows the INTERNAL-IP of each node. A node port answers on all of them, including nodes that run none of the Pods. Use the node port in the URL, not the Service port.

## Checks

- Service storefront-ext is of type NodePort
- The port entry with node port 32103 has Service port 8080
- The EndpointSlice of storefront-ext points at port 80 on the 2 storefront Pods
- A request from cp1 to the address of a worker node on port 32103 is answered

## Solution

```bash
k -n svc-services-03 expose deployment storefront --name=storefront-ext --type=NodePort \
  --port=8080 --target-port=80 --dry-run=client -o yaml > svc.yaml
vim svc.yaml                                   # add "nodePort: 32103" to the port entry
k -n svc-services-03 apply -f svc.yaml
```

The file after the edit:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: storefront-ext
spec:
  type: NodePort
  selector:
    app: storefront
  ports:
  - port: 8080
    targetPort: 80
    nodePort: 32103
    protocol: TCP
```

```bash
k -n svc-services-03 get service storefront-ext        # PORT(S) 8080:32103/TCP
k get nodes -o wide                                    # INTERNAL-IP column
curl -s -m 5 http://<node-ip>:32103 | head -n 4
```

Without an editor: create the Service with `expose` (no `--dry-run`), then set the node port with a patch.

```bash
k -n svc-services-03 patch service storefront-ext --type=json \
  -p '[{"op":"replace","path":"/spec/ports/0/nodePort","value":32103}]'
```

Why it works: a NodePort Service is a ClusterIP Service with one addition. kube-proxy opens the same port on every node and forwards what arrives there to the Service, which sends it to port 80 of one of the Pods. The path of a request is `nodeIP:32103`, then `ClusterIP:8080`, then `PodIP:80`. If you leave `nodePort` out, Kubernetes picks a free port from 30000-32767, which is why a task that names the port needs the field written out.
