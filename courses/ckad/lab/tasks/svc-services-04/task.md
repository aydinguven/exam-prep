---
id: svc-services-04
title: A Service that finds no Pods
domain: networking
competency: svc-services
host: cp1
minutes: 7
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Debug Services
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/
  - label: Labels and selectors
    url: https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/
---

## Task

In namespace `svc-services-04`, Deployment `tickets` runs 2 healthy nginx Pods that listen on port `80`. Other Pods in the namespace are meant to reach them at `http://tickets`, but no request ever gets an answer.

Find the cause and fix the Service `tickets`.

Do not change the Deployment, its Pods or their labels, and do not create another Service.

## Hints

### Hint

Start with what the Service sends traffic to: `kubectl -n svc-services-04 describe service tickets` and look at the `Endpoints:` line, or `kubectl -n svc-services-04 get endpointslices`. A Service without endpoints has nowhere to send a request.

### Hint

A Service lists a Pod as endpoint only if the Pod carries **every** label in the Service selector. Compare `kubectl get service tickets -o wide` (SELECTOR column) with `kubectl get pods --show-labels`.

### Hint

The selector asks for a label that no Pod has. Open `kubectl edit service tickets` and delete that line under `spec.selector`. The other two labels are right.

## Checks

- The selector of Service tickets no longer asks for the label release
- The EndpointSlice of Service tickets lists the 2 tickets Pods, whose labels are unchanged
- A client Pod in the namespace gets an answer from http://tickets

## Solution

```bash
k -n svc-services-04 describe service tickets        # Endpoints: <none>
k -n svc-services-04 get service tickets -o wide     # SELECTOR app=tickets,release=v2,track=stable
k -n svc-services-04 get pods --show-labels          # app=tickets,track=stable: no release label
k -n svc-services-04 get pods -l app=tickets,release=v2,track=stable    # No resources found

k -n svc-services-04 patch service tickets --type=json \
  -p '[{"op":"remove","path":"/spec/selector/release"}]'

k -n svc-services-04 get endpointslices              # two Pod IPs, port 80
k -n svc-services-04 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://tickets
```

`kubectl edit service tickets` and deleting the line `release: v2` does the same.

Why it works: the labels in a Service selector are combined with AND. The Pods carry `app=tickets` and `track=stable`, but the selector also asked for `release=v2`, so not a single Pod matched, the EndpointSlice stayed empty and the Service had nowhere to send traffic. Removing the extra label makes both Pods match, and the EndpointSlice controller adds their IPs within a second. Putting the label on the Pods would also have filled the endpoints, but that changes the application to suit a wrong Service, and the task forbids it.
