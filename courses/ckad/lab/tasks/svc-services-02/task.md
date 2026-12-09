---
id: svc-services-02
title: Give a Deployment a stable address inside the cluster
domain: networking
competency: svc-services
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Service
    url: https://kubernetes.io/docs/concepts/services-networking/service/
  - label: kubectl expose
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_expose/
---

## Task

In namespace `svc-services-02`, Deployment `catalog` runs 2 Pods. Their container listens on port `80`.

Create a Service so that other Pods in the cluster can reach the application at `http://catalog-svc:8080`:

- Name: `catalog-svc`
- Type: `ClusterIP`
- Service port: `8080`, forwarding to port `80` of the container
- The Service port has the name `http`

Do not change the Deployment.

## Hints

### Hint

`kubectl expose deployment <name>` creates a Service with the same selector as the Deployment, so you cannot get the labels wrong. `--port` is the port of the Service, `--target-port` the port of the container, `--name` the name of the Service.

### Hint

`kubectl expose` has no flag for the name of a port. Add `--dry-run=client -o yaml > svc.yaml` to write the Service to a file, add `name: http` to the entry under `ports:`, then `kubectl apply -f svc.yaml`.

### Hint

Verify with `kubectl -n svc-services-02 get service,endpointslices`. The EndpointSlice must show two addresses and port 80. If it shows none, compare the Service selector (`kubectl get service catalog-svc -o wide`) with `kubectl get pods --show-labels`.

## Checks

- Service catalog-svc is of type ClusterIP
- The Service port named http is 8080
- The EndpointSlice of catalog-svc points at port 80 on the 2 catalog Pods
- A client Pod in the namespace gets an answer from http://catalog-svc:8080

## Solution

```bash
k -n svc-services-02 get deploy catalog -o wide          # SELECTOR app=catalog,tier=api
k -n svc-services-02 expose deployment catalog --name=catalog-svc \
  --port=8080 --target-port=80 --dry-run=client -o yaml > svc.yaml
vim svc.yaml                                             # add "name: http" to the port entry
k -n svc-services-02 apply -f svc.yaml
```

The file after the edit:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: catalog-svc
spec:
  type: ClusterIP
  selector:
    app: catalog
    tier: api
  ports:
  - name: http
    port: 8080
    targetPort: 80
    protocol: TCP
```

```bash
k -n svc-services-02 get service,endpointslices
k -n svc-services-02 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://catalog-svc:8080
```

Without an editor: create the Service with `expose` (no `--dry-run`), then name the port with a patch.

```bash
k -n svc-services-02 patch service catalog-svc --type=json \
  -p '[{"op":"add","path":"/spec/ports/0/name","value":"http"}]'
```

Why it works: a Service finds its Pods by label. `kubectl expose` copies the selector of the Deployment (`app=catalog,tier=api`), so the EndpointSlice fills with the two Pod IPs. `port` is what clients use on the Service and `targetPort` is where the container listens, so `catalog-svc:8080` ends up on port 80 of a Pod. `kubectl create service clusterip catalog-svc --tcp=8080:80` would not work here: it always sets the selector `app=catalog-svc`, which matches no Pod, and it names the port `8080-80`.
