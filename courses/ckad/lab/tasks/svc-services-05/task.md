---
id: svc-services-05
title: Reach a Service in another namespace
domain: networking
competency: svc-services
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: DNS for Services and Pods
    url: https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/
  - label: kubectl set env
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_set/kubectl_set_env/
---

## Task

Two namespaces belong to this task:

- `svc-services-05` holds Deployment `frontend`. Its container `app` calls the URL in its environment variable `BACKEND_URL` every 5 seconds and writes the result to its log.
- `svc-services-05-db` holds the backend: Deployment `store` and Service `store`, which listens on port `8080`.

The frontend logs `backend unreachable` on every call, because `BACKEND_URL` is `http://store:8080`.

Make the frontend reach the backend by changing `BACKEND_URL` on Deployment `frontend` to the fully qualified DNS name of the Service, in the form `<service>.<namespace>.svc.cluster.local`. The complete value must be:

```
http://store.svc-services-05-db.svc.cluster.local:8080
```

Do not change anything in namespace `svc-services-05-db`, and do not create a Service in `svc-services-05`.

## Hints

### Hint

`kubectl -n svc-services-05 logs deploy/frontend --tail=5` shows the failing calls. A short name such as `store` is looked up in the Pod's own namespace only, and there is no Service `store` in `svc-services-05`.

### Hint

Every Service has the DNS name `<service>.<namespace>.svc.cluster.local`, which works from any namespace. Find the Service and its port with `kubectl -n svc-services-05-db get service`.

### Hint

`kubectl set env deployment/<name> KEY=value` changes an environment variable and starts a rollout. After the rollout, read the log again: it must say `backend ok`.

## Checks

- The frontend container sees BACKEND_URL as http://store.svc-services-05-db.svc.cluster.local:8080
- A request from the frontend Pod to its BACKEND_URL is answered
- The log of frontend reports backend ok

## Solution

```bash
k -n svc-services-05 logs deploy/frontend --tail=3       # backend unreachable: http://store:8080
k -n svc-services-05 get service                         # No resources found: nothing named store here
k -n svc-services-05-db get service store                # the real one, port 8080

k -n svc-services-05 set env deployment/frontend \
  BACKEND_URL=http://store.svc-services-05-db.svc.cluster.local:8080
k -n svc-services-05 rollout status deployment/frontend

k -n svc-services-05 exec deploy/frontend -- printenv BACKEND_URL
k -n svc-services-05 logs deploy/frontend --tail=3       # backend ok
```

Why it works: cluster DNS gives every Service the name `<service>.<namespace>.svc.cluster.local`. A Pod's resolver first tries a short name with the Pod's own namespace appended, so `store` was looked up as `store.svc-services-05.svc.cluster.local`, which does not exist. Naming the namespace removes the guess. `store.svc-services-05-db` would resolve as well, but the fully qualified name is the one that works from anywhere and is what the task asked for. Environment variables are read when a container starts, so the change needs new Pods: `kubectl set env` edits the Pod template, and the Deployment rolls out a replacement.
