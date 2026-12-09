---
id: f-objects
title: Core objects
domain: foundations
competency: f-objects
order: 4
minutes: 25
---

## The idea

Seven object types carry most of the exam. Each solves one problem, and they are not wired together by name or by nesting. They find each other through **labels**.

A **label** is a `key=value` tag you stick on an object, such as `app=web`. A **selector** is a query for labels, such as "everything with `app=web`". A Deployment owns the Pods its selector matches. A Service sends traffic to the Pods its selector matches. If the labels and the selector disagree by one letter, nothing errors: the Service simply has no Pods behind it. Most "it does not work" tasks about these objects are a label mismatch.

## What each object is for

| Object | Problem it solves | Remember |
|---|---|---|
| **Pod** | Runs one or more containers that share an IP address and volumes. The smallest thing you can run. | A Pod is disposable. If it dies or its node dies, nobody brings a bare Pod back, and a new Pod gets a new IP. |
| **ReplicaSet** | Keeps N identical Pods running. Creates Pods from a template when too few match its selector, deletes some when too many. | You almost never create one yourself. |
| **Deployment** | Manages ReplicaSets so you can change the Pod template (a new image) with a rolling update and roll back. | This is what you create for any long-running app. |
| **Service** | A stable IP and DNS name in front of a changing set of Pods, with load balancing across them. | Types: `ClusterIP` (inside the cluster only, the default), `NodePort` (also a port on every node), `LoadBalancer`. |
| **Namespace** | A folder that separates names, permissions and quotas. | Nodes, PersistentVolumes and Namespaces themselves are not in any namespace. |
| **ConfigMap** | Non-secret configuration as key-value pairs, given to Pods as environment variables or files. | Changing it does not restart Pods. |
| **Secret** | The same for passwords, tokens and keys. | Values are base64-encoded, which is not encryption. |

The ownership chain is **Deployment -> ReplicaSet -> Pods**. Pod names show it: `web-6d5f7c9b8-x2k4q` is Deployment `web`, ReplicaSet `web-6d5f7c9b8`, Pod suffix `x2k4q`.

## How labels connect them

This is what `kubectl create deployment web --image=nginx:1.27 --replicas=2` followed by `kubectl expose deployment web --port=80` produces, with the generated noise removed. The three places marked with arrows must agree:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  labels:
    app: web              # label on the Deployment itself; used by nothing below
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web            # <-- 1. which Pods this Deployment owns
  template:               # the Pod template: everything below is a Pod
    metadata:
      labels:
        app: web          # <-- 2. the label each Pod gets; must match 1
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
---
apiVersion: v1
kind: Service
metadata:
  name: web
spec:
  type: ClusterIP
  selector:
    app: web              # <-- 3. which Pods receive traffic; must match 2
  ports:
  - port: 80              # the port of the Service
    targetPort: 80        # the port the container listens on
```

Two port numbers confuse everyone once. `port` is where clients connect to the Service. `targetPort` is where the container listens. They can differ: `--port=8080 --target-port=80` lets clients use `web:8080` while nginx still listens on 80.

For each Service the control plane keeps an **EndpointSlice**: the current list of IPs of ready Pods that match the selector. It is the proof of whether the wiring works. An empty list means the selector matches no ready Pod.

Inside the cluster a Service is reachable by name through CoreDNS: `web` from the same namespace, `web.shop` from another namespace, `web.shop.svc.cluster.local` in full.

## Build one end to end

Type this in the lab. Every line is imperative; no YAML is written.

```bash
kubectl create namespace shop
kubectl config set-context --current --namespace=shop

# Deployment -> ReplicaSet -> Pods
kubectl create deployment web --image=nginx:1.27 --replicas=2
kubectl get deploy,rs,pods --show-labels

# Service in front of the Pods; the selector is copied from the Deployment
kubectl expose deployment web --port=8080 --target-port=80
kubectl get svc web -o wide                    # the SELECTOR column shows app=web
kubectl get endpointslices -l kubernetes.io/service-name=web
kubectl get pods -o wide                       # the same IPs as in the EndpointSlice

# Call it by name from a throwaway client Pod
kubectl run client --image=busybox:1.36 --rm -it --restart=Never -- wget -qO- http://web:8080
```

Now add configuration:

```bash
kubectl create configmap web-config --from-literal=COLOR=blue
kubectl create secret generic web-secret --from-literal=API_KEY=abc123

# Give every key of both to the containers as environment variables
kubectl set env deployment/web --from=configmap/web-config
kubectl set env deployment/web --from=secret/web-secret
kubectl rollout status deployment/web

kubectl exec deploy/web -- env | grep -E 'COLOR|API_KEY'
kubectl get secret web-secret -o jsonpath='{.data.API_KEY}' | base64 -d; echo
```

`set env` changed the Pod template, so the Deployment made a new ReplicaSet and replaced the Pods. `kubectl get rs` now shows two: the old one scaled to 0, the new one at 2.

## See reconciliation and selectors at work

```bash
# Delete the Pods: the ReplicaSet notices 0 of 2 and creates replacements
kubectl delete pod -l app=web --wait=false
kubectl get pods

# Wait until two Pods are Running again, then take the label off one of them
POD=$(kubectl get pods -l app=web -o jsonpath='{.items[0].metadata.name}')
kubectl label pod "$POD" app-
kubectl get pods --show-labels
kubectl get endpointslices -l kubernetes.io/service-name=web
```

After removing the label there are three Pods. The unlabelled one still runs, but no longer matches any selector: the ReplicaSet does not count it (so it made a new one), and the Service no longer sends it traffic. Nothing was deleted and nothing reported an error. This is exactly what a wrong label looks like in a broken task.

Clean up:

```bash
kubectl config set-context --current --namespace=default
kubectl delete namespace shop
```

Deleting a namespace deletes everything in it, which is the fastest way to tidy up practice work.

## Finding a broken connection

| Symptom | Likely cause | Check |
|---|---|---|
| Service does not answer, EndpointSlice has no addresses | Service selector does not match the Pod labels, or the Pods are not Ready | `kubectl get svc -o wide` next to `kubectl get pods --show-labels` |
| EndpointSlice has addresses, connection refused | `targetPort` is not the port the container listens on | `kubectl describe svc`, compare with the container's port |
| `kubectl apply` of a Deployment says the selector does not match template labels | `spec.selector.matchLabels` and `spec.template.metadata.labels` differ | Make them equal |
| Name does not resolve from another namespace | Short name used across namespaces | Use `<service>.<namespace>` |
| Pod ignores a changed ConfigMap | Environment variables are read once at start | `kubectl rollout restart deployment/<name>` |

## Exam traps

- A Deployment's selector cannot be changed after creation. If it is wrong, delete and recreate the Deployment.
- `kubectl get endpoints` still works, but the Endpoints API is deprecated. Use `kubectl get endpointslices`.
- Editing a Pod that belongs to a Deployment. The next rollout throws your change away. Change the Deployment.
- Deleting a Deployment's Pod to "stop" it. It comes back. Scale the Deployment to 0 or delete the Deployment.
- Creating objects in `default` because the namespace flag was forgotten. Check with `kubectl get all -n <namespace>` before moving on.
- Reading a Secret and reporting the base64 text. Decode it with `base64 -d`.

## Find it in the docs

- [Pods](https://kubernetes.io/docs/concepts/workloads/pods/)
- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [Service](https://kubernetes.io/docs/concepts/services-networking/service/)
- [Labels and selectors](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/)
- [ConfigMaps](https://kubernetes.io/docs/concepts/configuration/configmap/) and [Secrets](https://kubernetes.io/docs/concepts/configuration/secret/)

## Try it

Work through the two command sections above in order, reading the output of every `get` before typing the next line. Then answer these from the cluster, not from memory:

```bash
kubectl -n kube-system get deploy coredns -o jsonpath='{.spec.selector.matchLabels}{"\n"}'
kubectl -n kube-system get svc kube-dns -o jsonpath='{.spec.selector}{"\n"}'
kubectl -n kube-system get endpointslices -l kubernetes.io/service-name=kube-dns
```

The DNS Service and the CoreDNS Deployment have different names, yet they are connected. The labels tell you how. Then do the core objects task.
