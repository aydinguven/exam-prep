---
id: net-services
title: Use ClusterIP, NodePort, LoadBalancer service types and endpoints
domain: networking
competency: net-services
order: 2
minutes: 27
---

## The idea

Pod IPs change every time a Pod is replaced. A **Service** gives a group of Pods one stable virtual IP and one DNS name. It finds its Pods with a **label selector**, not by name.

Three parts work together:

- The Service object: a name, a virtual IP (the ClusterIP), ports and a selector.
- **EndpointSlices**: lists of the Pod IPs that match the selector and are Ready. A controller keeps them up to date. They replace the older Endpoints API, which is deprecated.
- **kube-proxy** on every node: turns Services and EndpointSlices into kernel rules, so a connection to the ClusterIP ends up at one of the Pods.

## Service types

| Type | Reachable from | What you get |
|---|---|---|
| `ClusterIP` (default) | inside the cluster | a virtual IP from 10.96.0.0/12 |
| `NodePort` | outside, on every node's IP | a ClusterIP plus a port in 30000-32767 on all nodes |
| `LoadBalancer` | outside, through a cloud load balancer | a NodePort plus an external IP. Without a cloud provider, as in the lab, `EXTERNAL-IP` stays `<pending>` |
| Headless (`clusterIP: None`) | inside | no virtual IP. DNS returns the Pod IPs themselves. Used by StatefulSets |
| `ExternalName` | inside | no selector and no proxying. DNS returns a CNAME to an outside name |

## Three port fields

```yaml
apiVersion: v1
kind: Service
metadata:
  name: web-svc
  namespace: default
spec:
  type: NodePort
  selector:
    app: web              # must match the Pod labels, not the Deployment name
  ports:
  - name: http
    protocol: TCP
    port: 8080            # port of the Service (ClusterIP:8080)
    targetPort: 80        # port the container listens on
    nodePort: 30080       # port on every node, NodePort and LoadBalancer only
```

- `port` is what clients inside the cluster connect to.
- `targetPort` is where the Pod listens. It defaults to `port`. It may be the name of a container port.
- `nodePort` is chosen at random from the range if you leave it out.

The path of a request from outside is `nodeIP:nodePort`, then `ClusterIP:port`, then `PodIP:targetPort`.

## Create Services fast

`kubectl expose` copies the selector from an existing workload, which makes it the safest method:

```bash
# ClusterIP, different port and targetPort
kubectl expose deployment web --name=web-svc --port=8080 --target-port=80

# NodePort (the node port is random)
kubectl expose deployment web --name=web-np --type=NodePort --port=80

# Headless
kubectl expose deployment web --name=web-hl --port=80 --cluster-ip=None
```

`kubectl expose` has no flag for a fixed node port. Generate the YAML, add the field, apply:

```bash
kubectl expose deployment web --name=web-np --type=NodePort --port=80 \
  --dry-run=client -o yaml > svc.yaml
vim svc.yaml        # add "nodePort: 30080" under the port entry
kubectl apply -f svc.yaml
```

`kubectl create service` builds a Service without looking at any workload. Its selector is always `app=<service name>`, so it only fits when the Pods carry that exact label:

```bash
kubectl create service clusterip web --tcp=8080:80          # port:targetPort
kubectl create service nodeport web --tcp=80:80 --node-port=30080
kubectl create service clusterip web-hl --clusterip=None --tcp=80:80
kubectl create service externalname ext-db --external-name=db.example.com
```

To change the type of an existing Service, use `kubectl edit svc web` and change `type:`, or patch it:

```bash
kubectl patch svc web -p '{"spec":{"type":"NodePort"}}'
```

Two more fields under `spec`: `sessionAffinity: ClientIP` sends all requests from one client IP to the same Pod (the default is `None`; the flag is `kubectl expose ... --session-affinity=ClientIP`). `externalTrafficPolicy: Local` on a NodePort or LoadBalancer Service uses only Pods on the node that received the request, which keeps the client's source IP.

## Check the endpoints

A Service that does not answer almost always has no endpoints.

```bash
kubectl get svc web-svc -o wide                 # shows the selector
kubectl get endpointslices -l kubernetes.io/service-name=web-svc
kubectl get pods -l app=web -o wide --show-labels
kubectl describe svc web-svc                    # Endpoints line, quick view
```

| Symptom | Cause | Fix |
|---|---|---|
| EndpointSlice has no addresses | Selector does not match the Pod labels | Correct the selector or the labels |
| EndpointSlice has no addresses, labels match | Pods are not Ready | Fix the Pods or their readiness probe |
| Addresses listed, `Connection refused` | Wrong `targetPort` | Set it to the port the container listens on |
| Works on the ClusterIP, not on the node port | Wrong port used, or a firewall | Use `nodeIP:nodePort`, not `port` |
| Name does not resolve from another namespace | Short name used | Use `<service>.<namespace>` |

## A Service without a selector

A Service normally finds its Pods through the selector, and Kubernetes writes the EndpointSlice. Leave the selector out and nothing is written: you supply the addresses yourself. That is how a Service name inside the cluster points at a fixed IP, such as a database outside the cluster.

```yaml
apiVersion: v1
kind: Service
metadata:
  name: legacy-db
spec:                              # no selector
  ports:
  - name: db
    protocol: TCP
    port: 5432
    targetPort: 5432
---
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: legacy-db-1
  labels:
    kubernetes.io/service-name: legacy-db    # this label ties the slice to the Service
addressType: IPv4                  # the fields are top level: there is no spec
ports:
- name: db                         # same name as the Service port
  protocol: TCP
  port: 5432
endpoints:
- addresses:
  - 192.168.1.50
```

## Exam traps

- Mixing up `port` and `targetPort`. `--port` is the Service side.
- Using `kubectl create service` for a Deployment whose Pods have other labels. The Service is created without error and has no endpoints.
- A fixed node port outside 30000-32767 is rejected.
- Deleting and recreating a Service when the task says "change". A ClusterIP Service gets a new IP that way. Edit or patch instead.
- Looking only at `kubectl get endpoints`. It still works as a legacy view, but learn `kubectl get endpointslices`.

## Find it in the docs

- [Service](https://kubernetes.io/docs/concepts/services-networking/service/)
- [EndpointSlices](https://kubernetes.io/docs/concepts/services-networking/endpoint-slices/)
- [Debug Services](https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/)
- [kubectl expose](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_expose/)

## Try it

```bash
kubectl create namespace try-svc
kubectl -n try-svc create deployment web --image=nginx:1.27 --replicas=2
kubectl -n try-svc expose deployment web --name=web-svc --port=8080 --target-port=80
kubectl -n try-svc get svc,endpointslices -o wide

kubectl -n try-svc run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://web-svc:8080

# Break the selector and watch the endpoints disappear
kubectl -n try-svc patch svc web-svc -p '{"spec":{"selector":{"app":"nope"}}}'
kubectl -n try-svc get endpointslices

kubectl delete namespace try-svc
```

Then do the tasks for this topic.
