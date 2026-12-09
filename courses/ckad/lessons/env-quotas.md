---
id: env-quotas
title: Requests, limits and quotas in a namespace
domain: environment
competency: env-quotas
order: 3
minutes: 20
---

## The idea

A namespace is usually shared by a team, and the cluster administrator caps what the team may use in it. Two objects do that:

- A **ResourceQuota** is a budget for the whole namespace: the sum of all CPU and memory requests and limits, and the number of objects.
- A **LimitRange** is a rule per container: default requests and limits for containers that set none, and the smallest and largest values allowed.

Both work at admission, the moment a Pod is created. A Pod that does not fit is rejected and never exists. Pods that already run are left alone when you add or change either object.

A **request** is what a container reserves, a **limit** is the most it may use. The resources lesson explains both; here you only need to know that every container can set them for `cpu` and `memory`.

## ResourceQuota

```bash
kubectl -n team-a create quota team-quota \
  --hard=pods=10,requests.cpu=2,requests.memory=2Gi,limits.cpu=4,limits.memory=4Gi,count/deployments.apps=5

kubectl -n team-a describe quota team-quota      # Used next to Hard
kubectl -n team-a get quota
```

`quota` is the short name of `resourcequota`. The manifest behind the command:

```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: team-quota
  namespace: team-a
spec:
  hard:
    pods: "10"                     # Pods that are not finished
    requests.cpu: "2"              # sum of the CPU requests of all Pods
    requests.memory: 2Gi
    limits.cpu: "4"                # sum of the CPU limits
    limits.memory: 4Gi
    count/deployments.apps: "5"    # object count: count/<resource>.<group>
```

| Key | Counts |
|---|---|
| `requests.cpu`, `requests.memory` | the requests of all running and pending Pods (`cpu` and `memory` mean the same) |
| `limits.cpu`, `limits.memory` | their limits |
| `pods`, `services`, `configmaps`, `secrets`, `persistentvolumeclaims` | objects of that kind |
| `count/deployments.apps`, `count/jobs.batch` | any resource, written `count/<resource>.<group>` |

The rule that surprises people: as soon as a quota names `requests.cpu`, `limits.memory` or one of the other compute keys, **every new Pod must set that value** for each container. A Pod without it is rejected:

```
Error from server (Forbidden): pods "web" is forbidden: failed quota: team-quota: must specify requests.cpu for: web
```

A Pod that sets the value but does not fit gets a different message, with the numbers:

```
Error from server (Forbidden): pods "web" is forbidden: exceeded quota: team-quota, requested: requests.cpu=500m, used: requests.cpu=1800m, limited: requests.cpu=2
```

## LimitRange

There is no `kubectl create limitrange`. Copy the manifest from the docs page and edit it:

```yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: container-defaults
  namespace: team-a
spec:
  limits:
  - type: Container
    defaultRequest:        # request for a container that sets none
      cpu: 100m
      memory: 128Mi
    default:               # limit for a container that sets none
      cpu: 500m
      memory: 256Mi
    min:                   # no container may request less
      cpu: 50m
    max:                   # no container may have a higher limit
      cpu: "1"
      memory: 1Gi
```

```bash
kubectl -n team-a apply -f limitrange.yaml
kubectl -n team-a describe limitrange container-defaults
kubectl describe namespace team-a          # shows quotas and limit ranges together
```

| The container sets | It gets |
|---|---|
| nothing | request from `defaultRequest`, limit from `default` |
| only a limit | request equal to its limit, not `defaultRequest` |
| only a request | its request, and the limit from `default` |
| a limit above `max` or a request below `min` | the Pod is rejected |

## How the two work together

The LimitRange is applied first and fills in the missing values. The quota then counts the result. So in a namespace with a compute quota:

- without a LimitRange, a Pod with no requests is rejected (`must specify ...`);
- with a LimitRange that has defaults, the same Pod is admitted and the defaults are charged to the quota.

That is why the two are normally created as a pair.

## When a Deployment hits the quota

A quota checks Pods, not Deployments. The Deployment is created without any error, and its ReplicaSet is then refused when it tries to create Pods.

```bash
kubectl -n team-a get deploy                       # READY 2/4, and it stays that way
kubectl -n team-a describe deploy web              # condition ReplicaFailure: FailedCreate
kubectl -n team-a describe rs                      # Events: Warning FailedCreate ... exceeded quota
kubectl -n team-a get events --sort-by=.lastTimestamp
kubectl -n team-a describe quota                   # which key is full
```

| Symptom | Cause | Fix |
|---|---|---|
| `0/4` ready, no Pods, `must specify requests.cpu` | quota names a value the Pods do not set | set it in the Pod template, or add a LimitRange with defaults |
| `2/4` ready, `exceeded quota` | the Pods together ask for more than the budget | lower the requests or the replicas; or have the quota raised |
| Pod rejected with `maximum cpu usage per Container` | limit above the LimitRange `max` | lower the limit |
| New LimitRange, Pods unchanged | it only acts on new Pods | `kubectl rollout restart deployment/<name>` |

## Exam traps

- Quantities come back in their shortest form: `1000m` is shown as `1`, `1024Mi` as `1Gi`.
- Object counts in YAML are strings: `pods: "10"`.
- A rolling update needs room for the extra Pods it starts. With a quota that is exactly full, the new Pods are refused and the rollout hangs.
- `kubectl run` with a Pod that has no requests fails at once in a namespace with a compute quota. The same Pod template in a Deployment fails silently: look at the ReplicaSet.
- The quota counts requests, not real usage. Idle Pods use up the budget too.

## Find it in the docs

- [Resource quotas](https://kubernetes.io/docs/concepts/policy/resource-quotas/)
- [Limit ranges](https://kubernetes.io/docs/concepts/policy/limit-range/)
- [Configure memory and CPU quotas for a namespace](https://kubernetes.io/docs/tasks/administer-cluster/manage-resources/quota-memory-cpu-namespace/)
- [Configure default memory requests and limits for a namespace](https://kubernetes.io/docs/tasks/administer-cluster/manage-resources/memory-default-namespace/)

## Try it

```bash
kubectl create namespace try-quota
kubectl -n try-quota create quota demo --hard=pods=3,requests.cpu=300m
kubectl -n try-quota run a --image=nginx:1.27                       # Forbidden: must specify requests.cpu
kubectl -n try-quota create deployment web --image=nginx:1.27 --replicas=4
kubectl -n try-quota get deploy                                     # 0/4, no error shown
kubectl -n try-quota describe rs | tail -n 4                        # FailedCreate
kubectl -n try-quota set resources deployment web --requests=cpu=100m
kubectl -n try-quota get deploy,pods                                # 3/4: the budget is used up
kubectl -n try-quota describe quota demo
kubectl delete namespace try-quota
```

Then do the tasks for this topic.
