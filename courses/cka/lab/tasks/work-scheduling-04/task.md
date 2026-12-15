---
id: work-scheduling-04
title: Keep a Deployment in two zones with node affinity
domain: workloads
competency: work-scheduling
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Assigning Pods to nodes
    url: https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/
  - label: Assign Pods to nodes using node affinity
    url: https://kubernetes.io/docs/tasks/configure-pod-container/assign-pods-nodes-using-node-affinity/
---

## Task

The worker nodes carry a zone label with the key `work-scheduling-04-zone`: `w1` has the value `east`, `w2` has the value `north`.

In namespace `work-scheduling-04`, create a Deployment named `edge` with image `nginx:1.27` and `2` replicas. Its Pods may run only on nodes whose label `work-scheduling-04-zone` has the value `east` or `west`. This is a hard requirement: a Pod that cannot be placed on such a node must stay `Pending`.

Do not change the labels of the nodes.

## Hints

### Hint

A `nodeSelector` can only ask for one exact value per label. "One of these values" needs node affinity with the operator `In`.

### Hint

Generate the Deployment with `kubectl create deployment edge --image=nginx:1.27 --replicas=2 --dry-run=client -o yaml > edge.yaml` and add an `affinity` block under `spec.template.spec`, at the same level as `containers`.

### Hint

The hard form is `affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms`: a list of terms, each with `matchExpressions`, each expression with `key`, `operator` and `values`. Copy the example from the docs page "Assigning Pods to nodes".

## Checks

- Deployment edge uses image nginx:1.27 and has 2 ready replicas
- The Pod template has a required node affinity on the label work-scheduling-04-zone with the operator In
- The affinity allows exactly the values east and west
- All Pods of the namespace run on w1
- The zone labels of w1 and w2 are unchanged

## Solution

```bash
k -n work-scheduling-04 create deployment edge --image=nginx:1.27 --replicas=2 --dry-run=client -o yaml > edge.yaml
vim edge.yaml
```

Add the `affinity` block to the Pod template:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: edge
  namespace: work-scheduling-04
  labels:
    app: edge
spec:
  replicas: 2
  selector:
    matchLabels:
      app: edge
  template:
    metadata:
      labels:
        app: edge
    spec:
      affinity:
        nodeAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
            nodeSelectorTerms:
            - matchExpressions:
              - key: work-scheduling-04-zone
                operator: In
                values: ["east", "west"]
      containers:
      - name: nginx
        image: nginx:1.27
```

```bash
k apply -f edge.yaml
k -n work-scheduling-04 get pods -o wide
```

Why it works: `requiredDuringSchedulingIgnoredDuringExecution` is a rule the scheduler must satisfy. A node passes when it matches one of the `nodeSelectorTerms`, and a term matches when all its expressions do. The expression accepts the values `east` and `west`. Only `w1` carries one of them, so both Pods land there, and no Pod can go to `w2` (`north`). The preferred form would only be a wish and could place a Pod on `w2`.
