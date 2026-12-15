---
id: work-scheduling
title: Pod admission and scheduling
domain: workloads
competency: work-scheduling
order: 4
minutes: 30
---

## The idea

Two gates stand between `kubectl apply` and a running Pod.

1. **Admission**: the API server decides whether the Pod may exist at all. Namespace policies act here: a **LimitRange** fills in or rejects resource values, a **ResourceQuota** rejects Pods that would exceed the namespace budget. A rejected Pod is never created.
2. **Scheduling**: the scheduler picks a node. It first **filters** out nodes that cannot run the Pod (not enough free CPU or memory, wrong labels, taints), then **scores** the rest. If no node passes the filter, the Pod stays `Pending`.

Almost every scheduling task comes down to one rule: the scheduler counts **requests**, not real usage.

## Requests, limits and QoS

A **request** is what the container is guaranteed, and what the scheduler reserves on the node. A **limit** is the maximum: above the CPU limit the container is throttled, above the memory limit it is killed (`OOMKilled`). CPU is written in cores or millicores (`500m` = half a core), memory in `Mi` / `Gi`.

```bash
kubectl set resources deployment web --requests=cpu=100m,memory=64Mi --limits=cpu=200m,memory=128Mi
kubectl run web --image=nginx:1.27 --dry-run=client -o yaml > pod.yaml   # then add "resources:" under the container
```

From these values Kubernetes derives the Pod's QoS class, which decides who is evicted first when a node runs out of memory:

| QoS class | Condition | Evicted |
|---|---|---|
| `Guaranteed` | Every container has CPU and memory limits, and requests equal limits | Last |
| `Burstable` | At least one request or limit, but not Guaranteed | In between |
| `BestEffort` | No requests and no limits at all | First |

## Namespace policy: LimitRange and ResourceQuota

```yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: defaults
  namespace: team-a
spec:
  limits:
  - type: Container
    defaultRequest:        # request given to containers that state none
      cpu: 100m
      memory: 64Mi
    default:               # limit given to containers that state none
      cpu: 200m
      memory: 128Mi
    max:                   # a higher limit is rejected
      cpu: "1"
      memory: 512Mi
    min:                   # a lower request is rejected
      cpu: 50m
      memory: 32Mi
---
apiVersion: v1
kind: ResourceQuota
metadata:
  name: team-quota
  namespace: team-a
spec:
  hard:
    pods: "10"
    requests.cpu: "2"
    requests.memory: 2Gi
    limits.cpu: "4"
    limits.memory: 4Gi
```

```bash
kubectl -n team-a create quota team-quota --hard=pods=10,requests.cpu=2,requests.memory=2Gi
kubectl -n team-a describe quota team-quota       # Used versus Hard
```

A quota on `requests.cpu` or `limits.memory` makes that field **mandatory** for every new Pod in the namespace, unless a LimitRange supplies a default. Both only affect Pods created afterwards.

A quota can also count objects: `--hard=count/deployments.apps=5,count/secrets=10,services.nodeports=2,persistentvolumeclaims=4`.

## Steering Pods to nodes

One Deployment that uses most of the tools:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
spec:
  replicas: 2
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      priorityClassName: high-priority       # a PriorityClass that must exist
      nodeSelector:                          # simplest rule: node must have this label
        disktype: ssd
      affinity:
        nodeAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:    # hard: the node must match
            nodeSelectorTerms:                               # several terms are OR
            - matchExpressions:                              # expressions in one term are AND
              - key: kubernetes.io/os
                operator: In
                values: ["linux"]
          preferredDuringSchedulingIgnoredDuringExecution:   # soft: a wish
          - weight: 50
            preference:
              matchExpressions:
              - key: topology.kubernetes.io/zone
                operator: In
                values: ["zone-a"]
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:    # hard: a rule
          - labelSelector:
              matchLabels:
                app: api
            topologyKey: kubernetes.io/hostname              # never two api Pods on one node
      tolerations:
      - key: dedicated
        operator: Equal
        value: batch
        effect: NoSchedule
      topologySpreadConstraints:
      - maxSkew: 1
        topologyKey: kubernetes.io/hostname
        whenUnsatisfiable: ScheduleAnyway    # soft. DoNotSchedule, the default, is the hard form
        labelSelector:
          matchLabels:
            app: api
      containers:
      - name: nginx
        image: nginx:1.27
        resources:
          requests:
            cpu: 100m
            memory: 64Mi
```

| Tool | What it does |
|---|---|
| `nodeSelector` | Node must carry all listed labels. Add labels with `kubectl label node w2 disktype=ssd`. |
| Node affinity | Same idea with operators (`In`, `NotIn`, `Exists`, `DoesNotExist`, `Gt`, `Lt`) and a soft variant. The hard and the soft form nest differently, as the example shows. With a `nodeSelector` as well, both must be satisfied. |
| Pod affinity / anti-affinity | Place a Pod near, or away from, Pods with given labels. `topologyKey` defines "near": the same node, zone, etc. |
| Taint + toleration | A taint on a node repels Pods; a toleration lets a Pod ignore it. Effects: `NoSchedule`, `PreferNoSchedule`, `NoExecute` (also evicts running Pods). |
| `nodeName` | Names the node directly and skips the scheduler. Do not use it with a PVC whose StorageClass binds with `WaitForFirstConsumer`: nothing triggers the binding and the claim stays `Pending`. Pin the Pod with `nodeSelector: {kubernetes.io/hostname: w1}` instead. |
| PriorityClass | Higher-priority Pods are scheduled first and may preempt (evict) lower ones. `preemptionPolicy: Never` keeps the place in the queue without evicting anyone. `globalDefault: true` makes the class apply to Pods that name none. |
| Topology spread | Keeps the Pod count per node or zone within `maxSkew`. |

```bash
kubectl taint node w1 dedicated=batch:NoSchedule     # add
kubectl taint node w1 dedicated=batch:NoSchedule-    # remove (trailing minus)
kubectl label node w2 disktype-                      # remove a label
kubectl create priorityclass high-priority --value=100000 --description="important apps"
kubectl create priorityclass polite --value=5000 --preemption-policy=Never --global-default=false
```

A toleration does not attract a Pod to the tainted node. To reserve a node **and** send Pods there, combine a taint with a toleration plus a `nodeSelector` or node affinity.

## Why is my Pod Pending?

`kubectl describe pod <name>`, last lines. The `FailedScheduling` event counts nodes per reason.

| Event text | Cause | Fix |
|---|---|---|
| `Insufficient cpu` / `Insufficient memory` | Requests larger than any node's free capacity | Lower the requests or free capacity; check `kubectl describe node` under "Allocated resources" |
| `didn't match Pod's node affinity/selector` | No node has the label | Label a node or fix the selector |
| `had untolerated taint {key: value}` | Taint without matching toleration | Add the toleration or remove the taint |
| `didn't match pod anti-affinity rules` | More replicas than nodes allowed by the rule | Fewer replicas or a soft rule |
| `node(s) were unschedulable` | Node is cordoned | `kubectl uncordon` |
| No events, no Pods at all | Rejected at admission by quota or LimitRange | `kubectl describe rs`, `kubectl get events` |

## Exam traps

- `nodeSelector`, `affinity` and `tolerations` are fields of the Pod `spec`, next to `containers`, not inside a container. `resources` is inside the container.
- Most Pod fields are immutable. For a bare Pod: `kubectl get pod x -o yaml > x.yaml`, edit, `kubectl replace --force -f x.yaml`. For a Deployment, edit the template.
- A toleration with `operator: Exists` must not have a `value`.

## Find it in the docs

- [Assigning Pods to nodes](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/)
- [Taints and tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/)
- [Resource management for Pods and containers](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)
- [Resource quotas](https://kubernetes.io/docs/concepts/policy/resource-quotas/) and [Limit ranges](https://kubernetes.io/docs/concepts/policy/limit-range/)
- [Pod priority and preemption](https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/)
- [Pod topology spread constraints](https://kubernetes.io/docs/concepts/scheduling-eviction/topology-spread-constraints/)

## Try it

```bash
kubectl describe node cp1 | grep -i taint
kubectl get nodes --show-labels
kubectl describe node w1 | grep -A8 "Allocated resources"
kubectl create namespace try-sched
kubectl -n try-sched run big --image=nginx:1.27 --overrides='{"apiVersion":"v1","spec":{"nodeSelector":{"nope":"yes"}}}'
kubectl -n try-sched describe pod big | tail -5        # read the FailedScheduling event
kubectl -n try-sched get pod big -o jsonpath='{.status.qosClass}'; echo
kubectl delete namespace try-sched
```

Then do the tasks for this topic.
