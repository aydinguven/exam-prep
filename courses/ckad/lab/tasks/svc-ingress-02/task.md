---
id: svc-ingress-02
title: One host, two paths and a certificate
domain: networking
competency: svc-ingress
host: cp1
minutes: 9
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Ingress
    url: https://kubernetes.io/docs/concepts/services-networking/ingress/
  - label: Ingress TLS
    url: https://kubernetes.io/docs/concepts/services-networking/ingress/#tls
  - label: kubectl create ingress
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_ingress/
---

## Task

Namespace `svc-ingress-02` contains two applications, each behind its own Service, and a certificate:

| Service | Service port |
|---|---|
| `api` | `8080` |
| `status` | `9090` |

The Secret `portal-tls` (type `kubernetes.io/tls`) holds a certificate for `portal.example.com`.

Create an Ingress named `portal` in that namespace:

- IngressClass: `traefik`
- Host: `portal.example.com`
- Path `/api` with path type `Prefix` goes to Service `api` on port `8080`
- Path `/status` with path type `Exact` goes to Service `status` on port `9090`
- HTTPS for host `portal.example.com` uses the certificate in Secret `portal-tls`

The Ingress must have no other host and no other path. Do not change the Services or the Secret.

## Hints

### Hint

One `kubectl create ingress` command can carry several `--rule` options. Rules with the same host end up as several paths under one host. The format is `host/path=service:port`.

### Hint

The path type comes from the way the path is written in the rule: `/api*` gives `Prefix`, `/status` without a star gives `Exact`. Add `,tls=<secret name>` to the end of a rule to get the `tls` section for that host.

### Hint

If you prefer YAML, add `--dry-run=client -o yaml > ing.yaml` and check the file before applying it. `spec.tls` is a list next to `spec.rules`: each entry has `hosts` (a list) and `secretName`. The host under `tls` must be the same as the host of the rule.

## Checks

- Ingress portal uses the IngressClass traefik
- Every rule of Ingress portal is for host portal.example.com
- Path /api of that host has path type Prefix and goes to Service api on port 8080
- Path /status of that host has path type Exact and goes to Service status on port 9090
- Ingress portal has no path other than /api and /status
- The TLS entry that uses Secret portal-tls covers host portal.example.com

## Solution

```bash
k -n svc-ingress-02 get service,secret

k -n svc-ingress-02 create ingress portal --class=traefik \
  --rule="portal.example.com/api*=api:8080,tls=portal-tls" \
  --rule="portal.example.com/status=status:9090"

k -n svc-ingress-02 get ingress portal            # PORTS 80, 443
k -n svc-ingress-02 describe ingress portal
```

The same object as YAML:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: portal
  namespace: svc-ingress-02
spec:
  ingressClassName: traefik
  tls:
  - hosts:
    - portal.example.com
    secretName: portal-tls
  rules:
  - host: portal.example.com
    http:
      paths:
      - path: /api
        pathType: Prefix
        backend:
          service:
            name: api
            port:
              number: 8080
      - path: /status
        pathType: Exact
        backend:
          service:
            name: status
            port:
              number: 9090
```

Why it works: all paths of one host live in one rule, and each path has its own backend, so one host name can front several Services. `Prefix` matches `/api` and everything below it, such as `/api/v1/items`. `Exact` matches `/status` only, so `/status/full` is not routed. The `tls` section tells the controller to serve HTTPS for the listed host with the certificate and key from the Secret, which must be in the Ingress's namespace. The controller ends the TLS connection and talks plain HTTP to the Services.
