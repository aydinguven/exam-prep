---
id: net-ingress-01
title: Route two paths of one host to two Services
domain: networking
competency: net-ingress
host: cp1
minutes: 6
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

Namespace `net-ingress-01` contains two Services: `shop` (port `80`) and `blog` (port `8080`).

Create an Ingress named `site` in that namespace that:

- is handled by the IngressClass `traefik`,
- applies to the host `site.example.test` only,
- sends requests whose path starts with `/shop` to Service `shop` on port `80`,
- sends requests whose path starts with `/blog` to Service `blog` on port `8080`.

Both paths must use the path type `Prefix`.

## Hints

### Hint

`kubectl create ingress -h` shows the rule format: `--rule="host/path=service:port"`. One `--rule` per path, and `--class` for the IngressClass.

### Hint

By default the generated path type is `Exact`. A `*` at the end of the path turns it into `Prefix`: `/shop*` becomes path `/shop` with `pathType: Prefix`.

### Hint

Check the result with `kubectl -n net-ingress-01 describe ingress site`. Each path should show its Service with an endpoint address behind it.

## Checks

- Ingress site uses ingressClassName traefik
- Ingress site has one rule, for host site.example.test
- Path /shop with pathType Prefix goes to Service shop on port 80
- Path /blog with pathType Prefix goes to Service blog on port 8080

## Solution

```bash
k -n net-ingress-01 get svc

k -n net-ingress-01 create ingress site --class=traefik \
  --rule="site.example.test/shop*=shop:80" \
  --rule="site.example.test/blog*=blog:8080"

k -n net-ingress-01 describe ingress site
k -n net-ingress-01 get ingress site -o yaml
```

Why it works: an Ingress is a routing table for the controller named by `ingressClassName`, here Traefik. Both `--rule` flags use the same host, so kubectl puts the two paths under one rule for `site.example.test`. The trailing `*` makes each path a `Prefix` match, which matches `/shop` and everything below it. The backend port is the port of the Service (8080 for `blog`), not the port of the container behind it.
