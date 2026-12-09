---
id: net-ingress-02
title: Add TLS to an existing Ingress
domain: networking
competency: net-ingress
host: cp1
minutes: 6
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Ingress TLS
    url: https://kubernetes.io/docs/concepts/services-networking/ingress/#tls
  - label: Ingress
    url: https://kubernetes.io/docs/concepts/services-networking/ingress/
---

## Task

Namespace `net-ingress-02` contains an Ingress named `shop` that serves the host `shop.example.test` over plain HTTP. A certificate for that host has already been stored in the Secret `shop-tls` in the same namespace.

Change Ingress `shop` so that the controller serves `shop.example.test` over HTTPS with the certificate from Secret `shop-tls`.

Keep the existing host, path, backend and IngressClass as they are. Do not create a second Ingress.

## Hints

### Hint

TLS is configured in the Ingress itself, in a list called `spec.tls`. Each entry names the hosts it covers and the Secret that holds the certificate. The Ingress page in the docs has an example under "TLS".

### Hint

`kubectl -n net-ingress-02 edit ingress shop` and add a `tls:` block under `spec:`, at the same level as `rules:`. The host in `tls.hosts` must be the same as the host in the rule.

### Hint

After saving, `kubectl get ingress` shows `80, 443` in the PORTS column, and `kubectl describe ingress shop` has a `TLS:` section naming the Secret and the host.

## Checks

- Ingress shop has one TLS entry that uses Secret shop-tls
- The TLS entry covers host shop.example.test
- The rule for shop.example.test still sends / to Service shop on port 80
- Ingress shop still uses ingressClassName traefik

## Solution

```bash
k -n net-ingress-02 get ingress shop -o yaml
k -n net-ingress-02 get secret shop-tls        # type kubernetes.io/tls
k -n net-ingress-02 edit ingress shop
```

Add the `tls` block under `spec`:

```yaml
spec:
  ingressClassName: traefik
  tls:
  - hosts:
    - shop.example.test
    secretName: shop-tls
  rules:
  - host: shop.example.test
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: shop
            port:
              number: 80
```

```bash
k -n net-ingress-02 get ingress shop           # PORTS: 80, 443
k -n net-ingress-02 describe ingress shop
```

The same change without an editor:

```bash
k -n net-ingress-02 patch ingress shop --type=merge \
  -p '{"spec":{"tls":[{"hosts":["shop.example.test"],"secretName":"shop-tls"}]}}'
```

Why it works: `spec.tls` tells the controller to terminate HTTPS for the listed hosts with the certificate and key from the Secret, which must be of type `kubernetes.io/tls` and live in the Ingress's namespace. The controller picks the certificate by host name, so the host under `tls` has to match the host of the rule. The routing rule itself does not change: after decryption the request is matched by host and path as before.
