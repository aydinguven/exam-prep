---
id: net-gateway
title: Use the Gateway API to manage Ingress traffic
domain: networking
competency: net-gateway
order: 6
minutes: 30
---

## The idea

The **Gateway API** is the successor of Ingress. It does the same job, HTTP routing into the cluster, but splits the single Ingress object into three, one per role:

| Kind | Scope | Written by | Says |
|---|---|---|---|
| `GatewayClass` | cluster | the controller's installer | which controller implements Gateways of this class |
| `Gateway` | namespace | cluster operator | where to listen: ports, protocols, host names, TLS certificates |
| `HTTPRoute` | namespace | application team | which requests go to which Service |

The kinds are not built in. They are custom resources (CRDs) that are installed separately, and a controller must implement them. In the lab the CRDs are installed, Traefik is the controller and the GatewayClass is `traefik`. All three kinds use `apiVersion: gateway.networking.k8s.io/v1`. There is no `kubectl create` generator, so copy YAML from the docs.

```bash
kubectl get gatewayclass
kubectl api-resources --api-group=gateway.networking.k8s.io
```

## Gateway

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: shop-gw
  namespace: shop
spec:
  gatewayClassName: traefik
  listeners:
  - name: http                  # routes can refer to this name
    protocol: HTTP
    port: 80
    allowedRoutes:
      namespaces:
        from: Same              # Same (default), All or Selector
  - name: https
    protocol: HTTPS
    port: 443
    hostname: shop.example.test # optional filter on the host name
    tls:
      mode: Terminate           # default: decrypt here
      certificateRefs:
      - kind: Secret
        name: shop-tls          # TLS Secret in the Gateway's namespace
```

`allowedRoutes` decides which namespaces may attach routes to a listener. With `from: Selector` you add a `selector` with `matchLabels` for namespaces.

## HTTPRoute

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: shop-route
  namespace: shop
spec:
  parentRefs:                   # the Gateway(s) this route attaches to
  - name: shop-gw
    sectionName: https          # optional: one listener only
  hostnames:
  - shop.example.test
  rules:
  - matches:
    - path:
        type: PathPrefix        # or Exact
        value: /api
    backendRefs:
    - name: api                 # Service name
      port: 8080                # Service port
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: front-v1
      port: 80
      weight: 90                # 90% of the requests
    - name: front-v2
      port: 80
      weight: 10                # 10%: a canary release
```

- `parentRefs` is the link to the Gateway. Add `namespace:` when the Gateway lives elsewhere.
- A rule without `matches` matches every path (`PathPrefix /`).
- `weight` shares traffic in proportion. The default is 1, so two backends without weights get half each. Weight 0 sends nothing.
- Matches can also test `headers`, `queryParams` and `method`, for example `headers: [{name: x-version, value: v2}]` or `method: GET` next to `path`. Conditions inside one entry of `matches` must all hold. Several entries are alternatives.

## Redirects, rewrites and headers

What ingress controllers did with annotations, an HTTPRoute does with `filters`: a list inside a rule, next to `matches` and `backendRefs`.

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: shop-to-https
  namespace: shop
spec:
  parentRefs:
  - name: shop-gw
    sectionName: http               # the plain HTTP listener
  hostnames:
  - shop.example.test
  rules:
  - filters:                        # no backendRefs: the Gateway answers by itself
    - type: RequestRedirect
      requestRedirect:
        scheme: https
        statusCode: 301
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: shop-legacy
  namespace: shop
spec:
  parentRefs:
  - name: shop-gw
    sectionName: https
  hostnames:
  - shop.example.test
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /old
    filters:
    - type: URLRewrite              # the backend sees /new/... instead of /old/...
      urlRewrite:
        path:
          type: ReplacePrefixMatch
          replacePrefixMatch: /new
    - type: RequestHeaderModifier   # add, set or remove request headers
      requestHeaderModifier:
        add:
        - name: x-env
          value: prod
        remove: ["x-debug"]
    backendRefs:
    - name: api
      port: 8080
```

The field under a filter is its type with a small first letter. `requestRedirect.path` and `urlRewrite.path` take `ReplacePrefixMatch` or `ReplaceFullPath`. `ResponseHeaderModifier` has the same shape for response headers. One rule cannot have both a `RequestRedirect` and a `URLRewrite`.

## Across namespaces

Two different safety locks exist:

- A route in another namespace than its Gateway needs the listener's `allowedRoutes` to admit that namespace.
- A route pointing at a Service in another namespace (or a Gateway using a Secret from another namespace) needs a **ReferenceGrant** in the *target* namespace:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: ReferenceGrant
metadata:
  name: allow-shop-routes
  namespace: backend            # namespace of the Service being referenced
spec:
  from:
  - group: gateway.networking.k8s.io
    kind: HTTPRoute
    namespace: shop             # where the route lives
  to:
  - group: ""                   # core API group
    kind: Service
```

Older CRD versions serve this kind only as `v1beta1`. Check with `kubectl api-resources | grep -i referencegrant`.

## From Ingress to Gateway API

| Ingress | Gateway API |
|---|---|
| `spec.ingressClassName` | `Gateway.spec.gatewayClassName` |
| `spec.tls[].secretName` | Gateway listener: `protocol: HTTPS`, `tls.certificateRefs` |
| `spec.tls[].hosts`, `rules[].host` | listener `hostname` and `HTTPRoute.spec.hostnames` |
| `paths[].path` with `pathType: Prefix` | `matches[].path` with `type: PathPrefix` |
| `pathType: Exact` | `type: Exact` |
| `backend.service.name` and `port.number` | `backendRefs[].name` and `port` |
| `defaultBackend` | a rule matching `PathPrefix /` |
| (implicit) | `HTTPRoute.spec.parentRefs` naming the Gateway |

A migration task goes like this:

```bash
kubectl get ingress shop -o yaml          # read host, paths, backends, TLS Secret
vim gateway.yaml route.yaml               # write Gateway and HTTPRoute from the table
kubectl apply -f gateway.yaml -f route.yaml
kubectl describe gateway shop-gw
kubectl describe httproute shop-route
kubectl delete ingress shop               # only if the task asks for it
```

## Check

```bash
kubectl get gateway,httproute
kubectl describe httproute shop-route     # Status, Parents, Conditions
```

| Condition | Meaning when `True` |
|---|---|
| Gateway `Accepted` | the controller took the Gateway |
| Gateway `Programmed` | the listeners are live |
| HTTPRoute `Accepted` | the route attached to its parent |
| HTTPRoute `ResolvedRefs` | every backend Service and port exists |

In this lab Traefik only serves the ports of its own entry points, so a Gateway on port 80 or 443 may not reach `Programmed`. The object is still correct. The tasks check the spec.

## Exam traps

- `apiVersion: networking.k8s.io/v1` out of habit. The group is `gateway.networking.k8s.io`.
- `gatewayClassName` on the Gateway, `parentRefs` on the route. Swapping or omitting them leaves the route unattached.
- Ingress words in a route: it is `PathPrefix`, not `Prefix`, and `port: 80`, not `port.number`.
- Listener `hostname` and route `hostnames` that do not overlap: the route is not attached.
- Putting TLS on the HTTPRoute. Certificates belong on the Gateway listener.
- Forgetting a path or the host when migrating. Compare with the Ingress line by line.

## Find it in the docs

- [Gateway API (Kubernetes docs)](https://kubernetes.io/docs/concepts/services-networking/gateway/)
- [HTTP redirects and rewrites](https://gateway-api.sigs.k8s.io/guides/user-guides/http-redirect-rewrite/)
- [HTTP routing](https://gateway-api.sigs.k8s.io/guides/user-guides/http-routing/)
- [HTTP traffic splitting](https://gateway-api.sigs.k8s.io/guides/user-guides/traffic-splitting/)
- [Migrating from Ingress](https://gateway-api.sigs.k8s.io/guides/getting-started/migrating-from-ingress/)
- [ReferenceGrant](https://gateway-api.sigs.k8s.io/reference/api-types/referencegrant/)

## Try it

```bash
kubectl get gatewayclass traefik -o yaml
kubectl explain gateway.spec.listeners
kubectl explain httproute.spec.rules.backendRefs
kubectl get gateway,httproute -A
```

Then do the tasks for this topic.
