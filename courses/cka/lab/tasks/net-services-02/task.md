---
id: net-services-02
title: Publish a Deployment on a fixed node port
domain: networking
competency: net-services
host: cp1
minutes: 6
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

In namespace `net-services-02` there is a Deployment named `api` (image `httpd:2.4`, two Pods, containers listen on port `80`).

Make it reachable from outside the cluster on every node:

- Service name `api-np`, in namespace `net-services-02`
- Service port `80`, forwarding to container port `80`
- Node port exactly `31180`

When you are done, `curl http://w1:31180` on `cp1` must print `It works!`.

## Hints

### Hint

The Service type that opens a port on every node is `NodePort`. `kubectl expose ... --type=NodePort` creates one, but it picks a random node port.

### Hint

Generate the YAML with `--dry-run=client -o yaml > svc.yaml`, add a `nodePort:` line to the entry under `ports:`, then `kubectl apply -f svc.yaml`.

### Hint

`kubectl create service nodeport api-np --tcp=80:80 --node-port=31180` sets the node port in one go, but its selector becomes `app=api-np`, which matches no Pod here. If you use it, correct the selector to `app=api` afterwards.

## Checks

- Service api-np is of type NodePort
- Service api-np has port 80, targetPort 80 and nodePort 31180
- The EndpointSlice of api-np lists both api Pods
- A client Pod gets an answer from node w1 on port 31180

## Solution

```bash
k -n net-services-02 expose deployment api --name=api-np --type=NodePort --port=80 \
  --dry-run=client -o yaml > svc.yaml
vim svc.yaml
```

Add the `nodePort` line so the ports section reads:

```yaml
  ports:
  - port: 80
    protocol: TCP
    targetPort: 80
    nodePort: 31180
```

```bash
k apply -f svc.yaml
k -n net-services-02 get svc api-np
k -n net-services-02 get endpointslices -l kubernetes.io/service-name=api-np
curl http://w1:31180
```

Why it works: a NodePort Service is a ClusterIP Service plus a port that kube-proxy opens on every node. A request to `nodeIP:31180` is forwarded to Service port 80 and from there to port 80 of one of the Pods, on whichever node that Pod runs. `kubectl expose` has no flag for a fixed node port, so the quickest route is to generate the manifest and add the one line. The generated file already contains `namespace: net-services-02`, which is why `apply` needs no `-n`.
