---
id: svc-ingress
title: Use Ingress rules to expose applications
domain: networking
competency: svc-ingress
order: 3
minutes: 20
---

## The idea

A NodePort Service opens one odd port per application. For HTTP that does not scale: users expect `https://shop.example.com/cart`, not `http://10.0.0.12:31544`. An **Ingress** is a routing table for HTTP and HTTPS. It sorts incoming requests by **host name** and **URL path** and sends each to a Service, so many applications share one entry point.

Two things are involved, and only one of them is yours to write:

- The **Ingress resource**: the rules. "Requests for `shop.example.com/cart` go to Service `cart`, port 80."
- An **Ingress controller**: a proxy running in the cluster that reads Ingress resources and does the routing. Kubernetes ships none. Without a controller an Ingress is stored and nothing happens.

Each controller is announced by an **IngressClass**, and an Ingress picks one with `spec.ingressClassName`. The lab runs **Traefik**; its class is `traefik`. The exam names the class to use in the task text, and it may not be this one.

```bash
kubectl get ingressclass
```

One IngressClass can be marked as the default with the annotation `ingressclass.kubernetes.io/is-default-class: "true"`. An Ingress without `ingressClassName` then gets that class.

Two facts that differ from older study material. The ingress-nginx controller is retired: do not use its `nginx.ingress.kubernetes.io/...` annotations (`rewrite-target` and the like), they do nothing here. And the Ingress API is frozen: it stays supported, but new features go to its successor, the Gateway API, which is not part of the CKAD.

## Create an Ingress fast

```bash
kubectl create ingress web --class=traefik \
  --rule="shop.example.com/cart*=cart:80" \
  --rule="shop.example.com/pay=pay:8443"
```

A rule reads `host/path=service:port`. The `*` at the end of a path is not a wildcard in the path itself. It sets `pathType: Prefix` and is then dropped, so `/cart*` becomes path `/cart` with type `Prefix`. Without the star you get `pathType: Exact`. Rules with the same host become several paths under one host, and `/*` means "everything on this host". Leave the host out (`--rule="/cart*=cart:80"`) to match any host.

Two additions: `,tls=<secret>` at the end of a rule fills the `tls` section for its host, and `--default-backend=<service>:<port>` sets a default backend. Add `--dry-run=client -o yaml` to get YAML you can adjust.

## Every field in YAML

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: web
spec:
  ingressClassName: traefik        # which controller handles this Ingress
  defaultBackend:                  # optional: used when no rule matches
    service:
      name: landing
      port:
        number: 80
  tls:                             # optional: HTTPS for these hosts
  - hosts:
    - shop.example.com             # same host as in the rule
    secretName: shop-tls           # Secret of type kubernetes.io/tls, same namespace
  rules:
  - host: shop.example.com         # leave out to match every host
    http:
      paths:
      - path: /cart
        pathType: Prefix           # required
        backend:
          service:
            name: cart             # a Service in the Ingress's own namespace
            port:
              number: 80           # the Service port, not the container port
      - path: /pay
        pathType: Exact
        backend:
          service:
            name: pay
            port:
              name: https          # a Service port can also be given by its name
```

| `pathType` | Matches |
|---|---|
| `Prefix` | whole path segments: `/cart` matches `/cart` and `/cart/items`, not `/cartoon` |
| `Exact` | that path only: `/pay` matches, `/pay/` and `/pay/now` do not |
| `ImplementationSpecific` | whatever the controller decides. Avoid it |

A `host` may start with a wildcard: `"*.example.com"` matches `shop.example.com`, but not `example.com` and not `a.shop.example.com`, because the star stands for exactly one label.

A backend uses either `port.number` or `port.name`, never both. When several paths match, the longest one wins.

## TLS

The certificate and its key go into a Secret of type `kubernetes.io/tls` in the namespace of the Ingress. The Ingress refers to it by name:

```bash
kubectl create secret tls shop-tls --cert=tls.crt --key=tls.key
```

The controller then answers HTTPS for the hosts listed under `tls` and still talks plain HTTP to the Services. `kubectl get ingress` shows `80, 443` under PORTS once a `tls` section exists.

## Check and test

```bash
kubectl get ingress                  # CLASS, HOSTS, ADDRESS, PORTS
kubectl describe ingress web         # every path with its backend and the Pod IPs behind it
```

`describe` is the quickest check. A backend followed by Pod addresses is healthy. A backend followed by an error means the Service name is wrong.

A real request has to go through the controller, and it must carry the host name, because the rules match on it. The host is not in any DNS, so pass it as a header:

```bash
kubectl -n traefik get service       # find the node port mapped to port 80
curl -H "Host: shop.example.com" http://w1:<node-port>/cart
```

| Symptom | Cause |
|---|---|
| 404 from the controller | No route matches: wrong `Host`, wrong path, or `Exact` where `Prefix` was meant. Traefik also answers 404 when the backend Service or its port does not exist |
| 503 | The route exists but the Service behind it has no ready endpoints |
| No effect at all | `ingressClassName` names a class that no controller serves |

## Exam traps

- Forgetting `pathType`. The API rejects the Ingress.
- Forgetting the `*` in `kubectl create ingress` and getting `Exact` where the task asked for `Prefix`.
- Writing the container port in the backend. An Ingress points at the **Service** port.
- Pointing at a Service in another namespace. Backends and the TLS Secret must be in the namespace of the Ingress.
- Leaving out the class. If the cluster marks a default IngressClass, that one is filled in, which may not be the class the task asked for. Always write the class the task names.
- The old annotation `kubernetes.io/ingress.class`. Use the field `ingressClassName`.
- A typo in a Service name is accepted without any warning. Read `kubectl describe ingress` after every change.

## Find it in the docs

- [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)
- [Ingress controllers](https://kubernetes.io/docs/concepts/services-networking/ingress-controllers/)
- [kubectl create ingress](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_ingress/)

## Try it

```bash
kubectl create namespace try-ing
kubectl -n try-ing create deployment cart --image=nginx:1.27
kubectl -n try-ing expose deployment cart --port=80
kubectl -n try-ing create ingress web --class=traefik --rule="try.example.com/*=cart:80"
kubectl -n try-ing get ingress web -o yaml        # path / with pathType Prefix
kubectl -n try-ing describe ingress web

kubectl -n traefik get service
curl -H "Host: try.example.com" http://w1:<node-port>/

kubectl delete namespace try-ing
```

Then do the tasks for this topic.
