---
id: xa-12
title: Route two paths of one host with an Ingress
domain: networking
competency: net-ingress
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

Namespace `xa-12` contains two Services: `api` (port 8080) and `web` (port 80).

Create an Ingress named `site` in namespace `xa-12` that:

- uses the Ingress class `traefik`
- applies to the host `site.xa-12.test` only
- sends requests whose path starts with `/api` to Service `api` on port `8080`
- sends all other requests (path prefix `/`) to Service `web` on port `80`

Both paths must use path type `Prefix`.

## Hints

### Hint

`kubectl create ingress -h` shows an imperative form: `--rule="host/path=service:port"`. Repeat `--rule` for every path. The class is set with `--class`.

### Hint

In a rule, a path that ends in `*` gets path type `Prefix`; without the star it becomes `Exact`. So `/api*` produces path `/api` with type `Prefix`, and `/*` produces `/`.

### Hint

Check the result with `kubectl -n xa-12 describe ingress site`: it lists host, paths and the backends, and shows whether the Services were found. If you have time, send a real request through Traefik: find its node port with `kubectl -n traefik get svc` and run `curl -H 'Host: site.xa-12.test' http://w1:<nodeport>/api`.

## Checks

- Ingress site uses ingressClassName traefik
- The rules apply to host site.xa-12.test
- Path /api of type Prefix goes to Service api port 8080
- Path / of type Prefix goes to Service web port 80

## Solution

```bash
k -n xa-12 create ingress site --class=traefik \
  --rule="site.xa-12.test/api*=api:8080" \
  --rule="site.xa-12.test/*=web:80"

k -n xa-12 describe ingress site
```

The same as a manifest:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: site
  namespace: xa-12
spec:
  ingressClassName: traefik
  rules:
    - host: site.xa-12.test
      http:
        paths:
          - path: /api
            pathType: Prefix
            backend:
              service:
                name: api
                port:
                  number: 8080
          - path: /
            pathType: Prefix
            backend:
              service:
                name: web
                port:
                  number: 80
```

Why it works: an Ingress is only a set of routing rules. The Ingress controller that owns the class named in `ingressClassName` (Traefik here) reads the rules and configures its proxy. A request is matched first on the `Host` header and then on the path; with type `Prefix` the longest matching prefix wins, so `/api/users` goes to `api` and everything else falls through to `/` and `web`. The backend port is the Service port, not the container port.
