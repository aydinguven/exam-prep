---
id: xb-10
title: Pin a Deployment with node affinity and add a log sidecar
domain: workloads
competency: work-scheduling
host: cp1
minutes: 8
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Assigning Pods to nodes
    url: https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/
  - label: Sidecar containers
    url: https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/
---

## Task

Deployment `orders` in namespace `xb-10` runs two Pods. The container `app` appends to the file `/var/log/app/orders.log` on the volume `logs`.

1. Label node `w1` with `xb-10-disk=ssd`.
2. Change the Deployment so that its Pods may only be scheduled onto nodes carrying the label `xb-10-disk=ssd`. Use a required node affinity rule (`requiredDuringSchedulingIgnoredDuringExecution`) with the operator `In`.
3. Add a sidecar container named `log-tail`, image `busybox:1.36`, that runs `tail -F /var/log/app/orders.log` with the volume `logs` mounted at `/var/log/app`. It must be a native sidecar: started before the container `app`, running for the whole life of the Pod, and restarted on its own if it exits.

When you finish, the Deployment must have 2 ready replicas and `kubectl logs` of the container `log-tail` must show the order lines.

## Hints

### Hint

`kubectl label node w1 xb-10-disk=ssd` sets the label. For the rest, edit the Deployment (`kubectl -n xb-10 edit deploy orders`) or export it to a file, change it and `kubectl apply -f` it. Both changes go into `spec.template.spec`.

### Hint

The node affinity block is long and easy to get wrong from memory. Copy it from the docs page "Assigning Pods to nodes" (`affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms[].matchExpressions[]` with `key`, `operator: In`, `values`).

### Hint

A native sidecar is not a second entry under `containers`. It is an entry under `initContainers` that has `restartPolicy: Always`. That one field turns an init container into a container that starts first and then keeps running next to the main containers.

## Checks

- Node w1 has the label xb-10-disk=ssd
- Deployment orders requires nodes labelled xb-10-disk=ssd through required node affinity
- log-tail is an init container with restartPolicy Always and image busybox:1.36
- Two orders Pods are ready on w1, each with a running log-tail sidecar
- The sidecar prints the application log

## Solution

```bash
k label node w1 xb-10-disk=ssd

k -n xb-10 edit deployment orders
```

Add the two marked blocks under `spec.template.spec`:

```yaml
    spec:
      affinity:                                   # added
        nodeAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
            nodeSelectorTerms:
              - matchExpressions:
                  - key: xb-10-disk
                    operator: In
                    values:
                      - ssd
      initContainers:                             # added
        - name: log-tail
          image: busybox:1.36
          restartPolicy: Always
          command: ["tail", "-F", "/var/log/app/orders.log"]
          volumeMounts:
            - name: logs
              mountPath: /var/log/app
      containers:
        - name: app
          # unchanged
```

```bash
k -n xb-10 rollout status deployment/orders
k -n xb-10 get pods -o wide                       # 2/2 Running on w1
k -n xb-10 logs deploy/orders -c log-tail --tail=3
```

Why it works: required node affinity is a hard rule for the scheduler: a Pod is only placed on a node whose labels satisfy one of the `nodeSelectorTerms`. Only `w1` has `xb-10-disk=ssd`, so both Pods land there. An init container with `restartPolicy: Always` is a native sidecar: the kubelet starts it before the main containers, does not wait for it to finish, keeps it running as long as the Pod lives and restarts it if it stops. It counts in the READY column, which is why the Pods show `2/2`. Both containers mount the same `emptyDir` volume, so `tail -F` in the sidecar sees every line that `app` writes (`-F` keeps retrying until the file exists).
