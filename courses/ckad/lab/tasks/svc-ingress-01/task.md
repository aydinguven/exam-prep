---
id: svc-ingress-01
title: Route a host name to a Service
domain: networking
competency: svc-ingress
host: cp1
minutes: 5
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Ingress
    url: https://kubernetes.io/docs/concepts/services-networking/ingress/
  - label: kubectl create ingress
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_ingress/
---

## Task

In namespace `svc-ingress-01`, Deployment `shop-web` is exposed inside the cluster by Service `shop-web` on port `8080`.

Create an Ingress named `shop` in the same namespace:

- IngressClass: `traefik`
- Host: `shop.example.com`
- Path: `/` with path type `Prefix`
- Backend: Service `shop-web`, port `8080`

The Ingress must have no other host and no other path.

## Hints

### Hint

`kubectl create ingress <name> --class=<class> --rule="<host>/<path>=<service>:<port>"` builds the whole object. `kubectl create ingress -h` has examples of the rule format.

### Hint

In a rule, a path that ends in `*` gets path type `Prefix`. Without the `*` it is `Exact`. So a `Prefix` rule for `/` is written `shop.example.com/*`.

### Hint

Check the result with `kubectl -n svc-ingress-01 describe ingress shop`. The backend line must show `shop-web:8080` followed by the Pod address, not an error. The backend port is the port of the Service, not the port of the container.

## Checks

- Ingress shop uses the IngressClass traefik
- Ingress shop has one host, shop.example.com, and one path, /
- Path / of host shop.example.com has path type Prefix
- Path / of host shop.example.com goes to Service shop-web on port 8080

## Solution

```bash
k -n svc-ingress-01 get service shop-web                 # port 8080
k get ingressclass                                       # traefik

k -n svc-ingress-01 create ingress shop --class=traefik \
  --rule="shop.example.com/*=shop-web:8080"

k -n svc-ingress-01 describe ingress shop
```

The same object as YAML:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: shop
  namespace: svc-ingress-01
spec:
  ingressClassName: traefik
  rules:
  - host: shop.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: shop-web
            port:
              number: 8080
```

Why it works: an Ingress is a routing rule for the Ingress controller, here Traefik, which is chosen with `ingressClassName`. The rule says that HTTP requests whose `Host` header is `shop.example.com` and whose path starts with `/`, which is every path, go to port 8080 of Service `shop-web`. The Service then forwards to the Pods as usual. The backend names the Service port (8080), not the container port (80), and the Service must be in the same namespace as the Ingress.
