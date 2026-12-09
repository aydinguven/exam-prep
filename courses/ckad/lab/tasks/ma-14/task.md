---
id: ma-14
title: One host, two paths, two Services
domain: networking
competency: svc-ingress
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Ingress
    url: https://kubernetes.io/docs/concepts/services-networking/ingress/
  - label: kubectl create ingress
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_ingress/
---

## Task

In namespace `ma-14`, two Services already exist: `storefront` on port `80` and `search-api` on port `8080`.

Create an Ingress named `bookshop` in namespace `ma-14`:

- IngressClass: `traefik`
- Host: `books.example.com`
- Path `/` with path type `Prefix` goes to Service `storefront`, port `80`
- Path `/api/search` with path type `Exact` goes to Service `search-api`, port `8080`

The Ingress must have no other host and no other path. Do not change the Services.

## Hints

### Hint

`kubectl create ingress` accepts `--rule` more than once: one `--rule` per path, each with the same host.

### Hint

In a `--rule`, a path that ends in `*` gets path type `Prefix`; a path without `*` gets `Exact`. Run `kubectl create ingress -h` for the format `host/path=service:port`.

### Hint

`kubectl -n ma-14 create ingress bookshop --class=traefik --rule="books.example.com/*=storefront:80" --rule="books.example.com/api/search=search-api:8080"`. The port in a rule is the Service port, not the container port. Check the result with `kubectl -n ma-14 describe ingress bookshop`.

## Checks

- Ingress bookshop uses the IngressClass traefik
- Ingress bookshop has only the host books.example.com and exactly the paths / and /api/search
- Path / has path type Prefix and goes to Service storefront on port 80
- Path /api/search has path type Exact and goes to Service search-api on port 8080

## Solution

```bash
k -n ma-14 get services                    # storefront 80/TCP, search-api 8080/TCP

k -n ma-14 create ingress bookshop --class=traefik \
  --rule="books.example.com/*=storefront:80" \
  --rule="books.example.com/api/search=search-api:8080"

k -n ma-14 get ingress bookshop -o yaml
k -n ma-14 describe ingress bookshop
```

The same object as YAML:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: bookshop
  namespace: ma-14
spec:
  ingressClassName: traefik
  rules:
  - host: books.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: storefront
            port:
              number: 80
      - path: /api/search
        pathType: Exact
        backend:
          service:
            name: search-api
            port:
              number: 8080
```

Why it works: an Ingress is a set of HTTP routing rules that the Ingress controller of the named class, here Traefik, carries out. A request for host `books.example.com` is matched against the paths of that host. `Exact` matches only `/api/search` itself, so `/api/search/x` does not go to `search-api`. `Prefix` on `/` matches every path, so all other requests go to `storefront`; when several paths match, the longest one wins, so the more specific `/api/search` is not swallowed by `/`. Each backend names a Service in the Ingress's own namespace and that Service's port, `8080` for `search-api`, even though its container listens on `80`.
