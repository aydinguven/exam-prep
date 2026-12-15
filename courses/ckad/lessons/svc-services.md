---
id: svc-services
title: Provide and troubleshoot access to applications via Services
domain: networking
competency: svc-services
order: 2
minutes: 25
---

## The idea

Every Pod gets its own IP address, and loses it when it is replaced. A rollout, a crash or a node drain gives you new Pods with new IPs, so nothing should ever talk to a Pod IP directly.

A **Service** is the stable front for a group of Pods: one name and one virtual IP that stay the same while the Pods behind them change. Three parts work together:

- The **Service** holds a name, ports and a **label selector**. It finds Pods by their labels, never by the name of a Deployment.
- **EndpointSlices** list the IPs of the Pods that match the selector. A controller keeps them current. Only Pods that are Ready receive traffic. (`kubectl get endpoints` is the older, deprecated view of the same data.)
- **kube-proxy** on every node turns both into forwarding rules, so a connection to the Service lands on one of those Pods.

## Create a Service fast

`kubectl expose` reads the selector from an existing workload, so the labels cannot be wrong:

```bash
kubectl expose deployment web --name=web-svc --port=8080 --target-port=80
kubectl expose deployment web --name=web-np --type=NodePort --port=80
kubectl expose deployment web --port=80 --dry-run=client -o yaml > svc.yaml
kubectl expose pod cache --port=6379 --name=cache-svc      # a single Pod; it needs a label
kubectl run cache --image=redis:7 --port=6379 --expose     # Pod and ClusterIP Service in one step
```

`--dry-run=client -o yaml` prints the object instead of creating it. Use it whenever you need a field that has no flag, such as a port name or a fixed `nodePort`: write the file, edit it, `kubectl apply -f svc.yaml`.

`kubectl create service` does not look at any workload. Its selector is always `app=<service name>`, so it only fits Pods that carry exactly that label:

```bash
kubectl create service clusterip web --tcp=8080:80                    # port:targetPort
kubectl create service nodeport web --tcp=80:80 --node-port=32000
```

## The three ports

```yaml
apiVersion: v1
kind: Service
metadata:
  name: web-svc
spec:
  type: NodePort
  selector:
    app: web              # every label here must be on the Pod
  ports:
  - name: http            # required as soon as a Service has two ports
    protocol: TCP
    port: 8080            # the Service's own port: clients use web-svc:8080
    targetPort: 80        # the port the container listens on
    nodePort: 32000       # opened on every node, NodePort and LoadBalancer only
```

`targetPort` defaults to `port`. It may also be the **name** of a container port (`targetPort: http` when the container declares `ports: [{name: http, containerPort: 80}]`), which lets the Pods change their port number without touching the Service. `nodePort` is picked from 30000-32767 if you leave it out.

## Service types

| Type | Reachable from | What you get |
|---|---|---|
| `ClusterIP` (default) | inside the cluster | a virtual IP and a DNS name |
| `NodePort` | outside, on the IP of every node | a ClusterIP plus one port on all nodes |
| `LoadBalancer` | outside, through a cloud load balancer | a NodePort plus an external IP. The lab has no cloud, so `EXTERNAL-IP` stays `<pending>` |
| Headless (`clusterIP: None`) | inside | no virtual IP: DNS returns the Pod IPs themselves |
| `ExternalName` | inside | no selector: DNS answers with a CNAME to an outside name |

The last two have their own commands:

```bash
kubectl expose deployment db --name=db-headless --port=5432 --cluster-ip=None           # headless
kubectl create service externalname billing --external-name=billing.example.com       # ExternalName
```

In YAML a headless Service is a normal Service with `clusterIP: None` under `spec`, and an ExternalName Service has `type: ExternalName` and `externalName: billing.example.com` and no selector.

One more field: `sessionAffinity: ClientIP` under `spec` sends all requests of one client IP to the same Pod. The default is `None`.

## DNS names

Cluster DNS gives every Service a name. From a Pod you can write it three ways:

| Name | Works from |
|---|---|
| `web-svc` | Pods in the same namespace only |
| `web-svc.shop` | any namespace (`<service>.<namespace>`) |
| `web-svc.shop.svc.cluster.local` | any namespace, fully qualified |

## Test a Service

Test from inside the cluster, with a throwaway Pod that is deleted when the command ends:

```bash
kubectl run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://web-svc:8080
```

From your own shell on `cp1`, `kubectl port-forward` tunnels a local port to a Service without exposing anything:

```bash
kubectl port-forward service/web-svc 9000:8080 &      # local port:Service port
curl -s localhost:9000
kill %1
```

## Troubleshooting routine

Work from the Service towards the Pods:

```bash
kubectl get service web-svc -o wide            # type, ports and SELECTOR
kubectl describe service web-svc               # TargetPort and the Endpoints line
kubectl get endpointslices -l kubernetes.io/service-name=web-svc
kubectl get pods -l app=web -o wide            # use the Service's selector here
```

| Symptom | Cause | Fix |
|---|---|---|
| `Endpoints: <none>`, and the selector finds no Pods | Selector does not match the Pod labels (wrong value, or one label too many) | Correct the selector |
| `Endpoints: <none>`, the selector finds Pods that show `0/1` under READY | Pods are not Ready, usually a failing readiness probe | Fix the probe or the application |
| Endpoints listed, `connection refused` | `targetPort` is not the port the container listens on | Set `targetPort` to the container's port |
| `bad address`, the name does not resolve | Client is in another namespace, or the name is misspelled | Use `<service>.<namespace>` |
| Request hangs until it times out | A NetworkPolicy drops the traffic | `kubectl get networkpolicy` in the namespace of the Pods |

## Exam traps

- `--port` is the Service side, `--target-port` the container side. Swapping them gives `connection refused`.
- A Service created with `kubectl create service` for Pods that have other labels is accepted without error and has no endpoints.
- A node port answers on `nodeIP:nodePort`, not on the Service `port`. A fixed node port outside 30000-32767 is rejected.
- When a task says "fix" or "change" a Service, edit or patch it. Deleting and recreating gives it a new ClusterIP.
- Labels in a selector are combined with AND. One extra label is enough to match nothing.
- A Pod that is Running is not necessarily Ready. Read the READY column.

## Find it in the docs

- [Service](https://kubernetes.io/docs/concepts/services-networking/service/)
- [DNS for Services and Pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)
- [Debug Services](https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/)
- [EndpointSlices](https://kubernetes.io/docs/concepts/services-networking/endpoint-slices/)
- [kubectl expose](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_expose/)

## Try it

```bash
kubectl create namespace try-svc
kubectl -n try-svc create deployment web --image=nginx:1.27 --replicas=2
kubectl -n try-svc expose deployment web --name=web-svc --port=8080 --target-port=80
kubectl -n try-svc get service,endpointslices -o wide

kubectl -n try-svc run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://web-svc:8080
kubectl -n try-svc run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://web-svc.try-svc.svc.cluster.local:8080

# Break the selector and watch the endpoints disappear
kubectl -n try-svc patch service web-svc -p '{"spec":{"selector":{"app":"nope"}}}'
kubectl -n try-svc describe service web-svc

kubectl delete namespace try-svc
```

Then do the tasks for this topic.
