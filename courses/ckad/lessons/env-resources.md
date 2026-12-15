---
id: env-resources
title: Define resource requirements
domain: environment
competency: env-resources
order: 5
minutes: 22
---

## The idea

A container can use as much CPU and memory as its node has, unless you say otherwise. You say otherwise with two values per resource:

- A **request** is what the container needs. The scheduler adds up the requests of the Pods on each node and only places a Pod on a node that still has that much unreserved. It looks at requests, never at real usage.
- A **limit** is the most the container may use. The kernel enforces it while the container runs.

The two resources behave differently at the limit. CPU can be handed out in smaller slices, so a container at its CPU limit is **throttled**: it gets slower and keeps running. Memory cannot be taken back, so a container that goes over its memory limit is **killed**.

## Write them

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: api
spec:
  containers:
  - name: api
    image: nginx:1.27
    resources:
      requests:
        cpu: 250m          # a quarter of a core, reserved on the node
        memory: 128Mi
      limits:
        cpu: 500m          # throttled above this
        memory: 256Mi      # killed above this
```

Resources are normally set per container, and the Pod's request is then the sum over its containers. A Pod can also carry one `resources` block directly under `spec`, for `cpu` and `memory`: a budget that all its containers share (beta since v1.34 and on by default). Use the container form unless a task asks for Pod-level resources.

| Unit | Meaning |
|---|---|
| `1` CPU | one core. `500m` (millicores) is half a core, the same as `0.5` |
| `Mi`, `Gi` | powers of 1024: `128Mi` is 128 x 1024 x 1024 bytes |
| `M`, `G` | powers of 1000: `128M` is a little less than `128Mi` |
| `m` on memory | thousandths of a byte. `128m` of memory is a typo for `128Mi` |

## The fast way

```bash
kubectl set resources deployment api --requests=cpu=250m,memory=128Mi --limits=cpu=500m,memory=256Mi
kubectl set resources deployment api -c api --limits=memory=512Mi     # one container only

kubectl run api --image=nginx:1.27 --dry-run=client -o yaml > pod.yaml  # then add resources: by hand
```

`kubectl set resources` works on anything with a Pod template and starts a rollout. Without `-c` it changes every container. `kubectl run` no longer has the `--requests` and `--limits` flags of old study material: for a single Pod, generate the YAML and add the `resources:` block.

If you set only a limit, the request is set to the same value.

## What you see when it goes wrong

| Situation | What happens | Where to look |
|---|---|---|
| No node has the requested amount free | Pod stays `Pending`, event `FailedScheduling ... Insufficient cpu` (or `memory`) | `kubectl describe pod` |
| Container reaches its CPU limit | throttled, no event, no restart | `kubectl top pod` shows usage at the limit |
| Container exceeds its memory limit | killed and restarted; after a few times `CrashLoopBackOff` | `kubectl describe pod`: `Last State: Terminated`, `Reason: OOMKilled`, `Exit Code: 137` |
| Request higher than limit | manifest rejected: `must be less than or equal to cpu limit` | the error from `kubectl apply` |

`OOMKilled` means out of memory. Exit code 137 is 128 + 9, the number of the KILL signal. Restarting does not help: raise the memory limit or make the application use less.

```bash
kubectl get pod api -o jsonpath='{.status.containerStatuses[0].lastState.terminated.reason}{"\n"}'
kubectl top pod api --containers        # real usage, from metrics-server
```

## QoS classes

From the requests and limits Kubernetes derives a quality of service class for the Pod. When a node runs out of memory it evicts `BestEffort` Pods first and `Guaranteed` Pods last.

| Class | Condition |
|---|---|
| `Guaranteed` | every container has a CPU and a memory limit, and each request equals its limit |
| `Burstable` | at least one container has a request or a limit, but the Pod is not Guaranteed |
| `BestEffort` | no container has any CPU or memory request or limit |

```bash
kubectl get pod api -o jsonpath='{.status.qosClass}{"\n"}'
kubectl describe pod api | grep "QoS Class"
```

You never set the class yourself. The example Pod above is `Burstable`, because its limits are higher than its requests. One container without resources is enough to keep a Pod out of `Guaranteed`.

## Requests on the node

```bash
kubectl describe node w1
```

The section `Non-terminated Pods` lists the requests and limits of every Pod on the node, and `Allocated resources` shows the totals against the node's capacity. The limits may add up to more than 100%. The requests cannot, and that is the number the scheduler works with.

## Resize a running Pod

Changing the template of a Deployment rolls out new Pods. The CPU and memory of a Pod that already runs can be changed in place, through its `resize` subresource (stable since v1.35):

```bash
kubectl patch pod api --subresource resize --patch \
  '{"spec":{"containers":[{"name":"api","resources":{"requests":{"cpu":"400m"},"limits":{"cpu":"800m"}}}]}}'
kubectl edit pod api --subresource resize            # the same in an editor
kubectl get pod api -o jsonpath='{.spec.containers[0].resources}{"\n"}'
```

- Only CPU and memory can be resized, and the QoS class of the Pod cannot change. A `Guaranteed` Pod must stay `Guaranteed`, so raise its request and limit together.
- The container keeps running unless it says otherwise with `resizePolicy`, a list under the container with `resourceName` (`cpu` or `memory`) and `restartPolicy` (`NotRequired`, the default, or `RestartContainer`).
- A resize the node cannot give right now shows as the Pod condition `PodResizePending` in `kubectl describe pod`.

One more resource in one sentence:

- `ephemeral-storage` is a third resource you can request and limit the same way, and a Pod that writes more than its limit to its container filesystem, logs and `emptyDir` volumes is evicted.

## Exam traps

- `kubectl set resources` with only `--limits` also sets the requests, and the Pod becomes `Guaranteed`. Name both when the task gives both.
- In a Pod with several containers, add `-c <container>` or you change them all.
- `Mi` is not `M` and not `m`. The API shows values in their shortest form: `0.5` comes back as `500m`, `1024Mi` as `1Gi`.
- After changing a Deployment, wait with `kubectl rollout status` and check the new Pods, not the old ones.
- A Pod that is `Pending` because of its requests has no logs. Read the events.
- The namespace may add its own rules through a ResourceQuota or LimitRange. See the lesson on quotas.

## Find it in the docs

- [Resource management for Pods and containers](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)
- [Assign memory resources to containers and Pods](https://kubernetes.io/docs/tasks/configure-pod-container/assign-memory-resource/)
- [Assign CPU resources to containers and Pods](https://kubernetes.io/docs/tasks/configure-pod-container/assign-cpu-resource/)
- [Pod quality of service classes](https://kubernetes.io/docs/concepts/workloads/pods/pod-qos/)
- [kubectl set resources](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_set/kubectl_set_resources/)
- [Resize CPU and memory resources assigned to containers](https://kubernetes.io/docs/tasks/configure-pod-container/resize-container-resources/)

## Try it

```bash
kubectl create namespace try-resources
kubectl -n try-resources create deployment api --image=nginx:1.27
kubectl -n try-resources get pods -o jsonpath='{.items[*].status.qosClass}{"\n"}'     # BestEffort

kubectl -n try-resources set resources deployment api --requests=cpu=100m,memory=64Mi --limits=cpu=200m,memory=128Mi
kubectl -n try-resources rollout status deployment/api
kubectl -n try-resources get pods -o jsonpath='{.items[*].status.qosClass}{"\n"}'     # Burstable

kubectl -n try-resources set resources deployment api --requests=cpu=200m,memory=128Mi
kubectl -n try-resources rollout status deployment/api
kubectl -n try-resources get pods -o jsonpath='{.items[*].status.qosClass}{"\n"}'     # Guaranteed

kubectl describe node w1 | grep -A 8 "Allocated resources"
kubectl delete namespace try-resources
```

Then do the tasks for this topic.
