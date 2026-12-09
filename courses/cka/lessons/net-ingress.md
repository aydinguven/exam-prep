---
id: net-ingress
title: Know how to use Ingress controllers and Ingress resources
domain: networking
competency: net-ingress
order: 5
minutes: 20
---

## The idea

A NodePort Service exposes one application on one odd port. An **Ingress** lets many applications share one HTTP entry point and sorts requests by **host name** and **URL path**.

Two things are needed, and people confuse them:

- The **Ingress resource**: a routing table you write. "Requests for `shop.example.test/api` go to Service `api` on port 8080."
- An **Ingress controller**: a proxy running in the cluster that reads Ingress resources and does the routing. Kubernetes ships none. Without a controller an Ingress is accepted and nothing happens.

The lab runs **Traefik** as controller (namespace `traefik`, Service of type NodePort). An **IngressClass** names a controller. An Ingress chooses one with `spec.ingressClassName`.

```bash
kubectl get ingressclass          # lab: traefik
kubectl describe ingressclass traefik   # the is-default-class annotation marks the default
kubectl -n traefik get pods,svc
```

The older ingress-nginx controller is retired. Do not use it or its annotations. The Ingress API itself is frozen: it stays supported, but new features only arrive in the Gateway API (next lesson).

## An Ingress, line by line

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: shop
  namespace: shop
spec:
  ingressClassName: traefik        # which controller handles this
  tls:
  - hosts:
    - shop.example.test            # must equal the host in the rule
    secretName: shop-tls           # Secret of type kubernetes.io/tls, same namespace
  defaultBackend:                  # optional: used when no rule matches
    service:
      name: front
      port:
        number: 80
  rules:
  - host: shop.example.test        # leave out to match any host
    http:
      paths:
      - path: /api
        pathType: Prefix           # required
        backend:
          service:
            name: api              # Service in the same namespace
            port:
              number: 8080         # the Service port, not the targetPort
      - path: /
        pathType: Prefix
        backend:
          service:
            name: front
            port:
              number: 80
```

`pathType` has three values:

| Value | Matches |
|---|---|
| `Prefix` | whole path segments: `/api` matches `/api` and `/api/v1`, not `/apix` |
| `Exact` | that path only, case sensitive |
| `ImplementationSpecific` | whatever the controller decides. Avoid it |

The longest matching path wins. Backends must be Services in the Ingress's own namespace.

## Create it fast

```bash
kubectl create ingress shop --class=traefik \
  --rule="shop.example.test/api*=api:8080" \
  --rule="shop.example.test/*=front:80"
```

The rule format is `host/path=service:port`. A trailing `*` gives `pathType: Prefix`. Without it you get `Exact`. Leave the host empty (`--rule="/api*=api:8080"`) to match all hosts.

Add `,tls=<secret>` to a rule to fill the `tls` section, and `--default-backend=front:80` for a default backend:

```bash
kubectl create ingress shop --class=traefik \
  --rule="shop.example.test/*=front:80,tls=shop-tls"
```

Use `--dry-run=client -o yaml` if you need to adjust the result before creating it.

## TLS

The certificate and key live in a Secret of type `kubernetes.io/tls` in the same namespace as the Ingress:

```bash
kubectl create secret tls shop-tls --cert=tls.crt --key=tls.key
```

To add TLS to an existing Ingress, use `kubectl edit ingress shop` and insert the `tls` block from the example. The controller then terminates HTTPS and talks plain HTTP to the Pods.

## Check and test

```bash
kubectl get ingress                 # CLASS, HOSTS, ADDRESS, PORTS (443 appears with TLS)
kubectl describe ingress shop       # each path with the backend's endpoints
```

`describe` is the fastest check: a backend shown with `<error: services "x" not found>` or without endpoints is a typo in the Service name or port.

To send a real request, go through the controller's node port and set the `Host` header by hand, because the test host name is not in any DNS:

```bash
kubectl -n traefik get svc          # find the node port mapped to port 80
curl -H "Host: shop.example.test" http://w1:<node-port>/api
```

| Symptom | Cause |
|---|---|
| 404 from the controller | No rule matches: wrong host header, wrong path or `Exact` where `Prefix` was meant |
| 503 or "no available server" | Service has no endpoints, or wrong Service port |
| Ingress ignored | `ingressClassName` missing or wrong, and no default class |
| Certificate is the controller's default | Secret name wrong, wrong namespace, or `tls.hosts` differs from the rule host |

## IngressClass

```yaml
apiVersion: networking.k8s.io/v1
kind: IngressClass
metadata:
  name: example-class
  annotations:
    ingressclass.kubernetes.io/is-default-class: "true"
spec:
  controller: example.com/ingress-controller
```

The annotation makes a class the default for Ingresses without `ingressClassName`. You rarely create one yourself. The controller's installation does it. In the exam, always set `ingressClassName` explicitly to the class the task names.

## Exam traps

- Forgetting `pathType`. The API rejects the object.
- Forgetting the `*` in `kubectl create ingress` and ending up with `Exact`.
- Using the container port where the Service port is asked.
- The old annotation `kubernetes.io/ingress.class`. Use the `ingressClassName` field.
- A TLS Secret in another namespace than the Ingress.
- Writing nginx annotations such as `rewrite-target` from old study material. They do nothing here.

## Find it in the docs

- [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)
- [Ingress controllers](https://kubernetes.io/docs/concepts/services-networking/ingress-controllers/)
- [kubectl create ingress](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_ingress/)

## Try it

```bash
kubectl create namespace try-ing
kubectl -n try-ing create deployment front --image=nginx:1.27
kubectl -n try-ing expose deployment front --port=80
kubectl -n try-ing create ingress front --class=traefik --rule="front.example.test/*=front:80"
kubectl -n try-ing describe ingress front

kubectl -n traefik get svc
curl -H "Host: front.example.test" http://w1:<node-port>/

kubectl delete namespace try-ing
```

Then do the tasks for this topic.
