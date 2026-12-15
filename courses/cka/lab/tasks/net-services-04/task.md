---
id: net-services-04
title: Point a Service at an address outside the cluster
domain: networking
competency: net-services
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Services without selectors
    url: https://kubernetes.io/docs/concepts/services-networking/service/#services-without-selectors
  - label: EndpointSlices
    url: https://kubernetes.io/docs/concepts/services-networking/endpoint-slices/
---

## Task

A database runs outside the cluster at the address `10.250.0.10`, TCP port `5432`. Applications in namespace `net-services-04` must reach it under the Service name `legacy-db`, so that the address can change later without touching the applications.

In namespace `net-services-04` create:

1. A Service named `legacy-db` **without a selector**, with one port named `db`: port `5432`, target port `5432`, TCP.
2. An EndpointSlice named `legacy-db-1` that belongs to that Service and holds the address `10.250.0.10` with a port named `db`, number `5432`.

Nothing answers at that address in the lab. The objects are checked, not a connection.

## Hints

### Hint

A Service finds Pods through its selector and Kubernetes then writes the EndpointSlice. Without a selector nothing is written, and you supply the EndpointSlice yourself.

### Hint

`kubectl create service clusterip legacy-db --tcp=5432:5432 --dry-run=client -o yaml` gives a Service to start from. Remove the `selector` and set the port name.

### Hint

An EndpointSlice is `discovery.k8s.io/v1`. It has no `spec`: `addressType`, `ports` and `endpoints` are top-level fields. The label `kubernetes.io/service-name: legacy-db` ties it to the Service, and its port name must equal the Service's port name. The example is on the Service page under "Services without selectors".

## Checks

- Service legacy-db has no selector and a port named db with number 5432
- EndpointSlice legacy-db-1 carries the label kubernetes.io/service-name=legacy-db
- EndpointSlice legacy-db-1 has address type IPv4 and the address 10.250.0.10
- EndpointSlice legacy-db-1 has a port named db with number 5432

## Solution

```yaml
apiVersion: v1
kind: Service
metadata:
  name: legacy-db
  namespace: net-services-04
spec:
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
  namespace: net-services-04
  labels:
    kubernetes.io/service-name: legacy-db
addressType: IPv4
ports:
- name: db
  protocol: TCP
  port: 5432
endpoints:
- addresses:
  - 10.250.0.10
```

```bash
k apply -f legacy-db.yaml
k -n net-services-04 describe service legacy-db      # Endpoints: 10.250.0.10:5432
k -n net-services-04 get endpointslices -l kubernetes.io/service-name=legacy-db
```

Why it works: the Service still gets a ClusterIP and a DNS name, and kube-proxy forwards its traffic to whatever the EndpointSlices of that Service list. The label `kubernetes.io/service-name` is what makes a slice belong to a Service, and the port names connect the Service port to the slice port. Because the Service has no selector, the control plane never overwrites the slice you wrote.
