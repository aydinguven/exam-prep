---
id: ts-monitor
title: Monitor cluster and application resource usage
domain: troubleshooting
competency: ts-monitor
order: 3
minutes: 20
---

## The idea

Kubernetes keeps three different numbers about CPU and memory for every container, and exam tasks test whether you can tell them apart:

- **Request**: what the container is guaranteed. The scheduler adds up requests to decide which node has room. It is a reservation, not a measurement.
- **Limit**: the ceiling. The kernel enforces it while the container runs.
- **Actual usage**: what the container consumes right now. Kubernetes itself does not store this. An add-on called **metrics-server** asks every kubelet about every 15 seconds and serves the answers through the Metrics API. `kubectl top` reads that API.

So `kubectl describe` and `kubectl get -o yaml` show requests and limits (what was asked for), and only `kubectl top` shows usage (what is happening). If metrics-server is missing or unhealthy, `kubectl top` fails with `Metrics API not available`, and the Horizontal Pod Autoscaler stops working for the same reason.

Units: CPU is measured in millicores, `250m` is a quarter of one core. Memory is in bytes with binary suffixes, `128Mi` is 128 x 1024 x 1024 bytes.

## Read live usage with kubectl top

```bash
kubectl top nodes                         # usage and percentage of each node
kubectl top pods                          # Pods in the current namespace
kubectl top pods -n kube-system           # one namespace
kubectl top pods -A                       # every namespace
kubectl top pods -l app=web               # only Pods with this label
kubectl top pods --sort-by=cpu            # heaviest first; the only values are cpu and memory
kubectl top pods --sort-by=memory -A
kubectl top pod web-7c5d --containers     # one line per container instead of per Pod
kubectl top pods --sum                    # adds a total line
```

A typical exam task is "find the Pod with label X that uses the most CPU and write its name to a file". Sort, drop the header, take the first line, keep the first column:

```bash
kubectl top pods -n shop -l tier=web --sort-by=cpu --no-headers | head -n1 | awk '{print $1}' > /opt/answer.txt
cat /opt/answer.txt
```

With `-A` the first column is the namespace and the Pod name is the second column, so use `awk '{print $2}'`. Always `cat` the file afterwards: the check reads the file, not your screen.

Metrics for a new Pod take up to a minute to appear. Until then `kubectl top` leaves the Pod out or reports `metrics not available yet`. That is a delay, not a fault.

## If kubectl top does not work

```bash
kubectl -n kube-system get deployment metrics-server
kubectl -n kube-system logs deployment/metrics-server --tail=20
kubectl get apiservices v1beta1.metrics.k8s.io      # AVAILABLE must be True
```

metrics-server is a normal Deployment. If it is scaled to 0, crashing or not ready, fix it like any other workload.

## Requests, limits and what happens at the ceiling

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
        cpu: 100m          # the scheduler reserves this much
        memory: 64Mi
      limits:
        cpu: 500m          # above this the container is slowed down
        memory: 128Mi      # above this the container is killed
```

| Situation | What you see | Fix |
|---|---|---|
| Container uses more memory than its limit | Killed and restarted. `kubectl describe pod` shows `Last State: Terminated`, `Reason: OOMKilled`, `Exit Code: 137`. Restart count climbs, status becomes `CrashLoopBackOff` | Raise `limits.memory`, or make the application use less |
| Container wants more CPU than its limit | Nothing is killed. The container is throttled, so it is slow and `kubectl top` shows usage stuck at the limit | Raise `limits.cpu` |
| Sum of requests does not fit on any node | Pod stays `Pending`. Events say `Insufficient cpu` or `Insufficient memory` | Lower the requests or free up a node |
| Node itself runs out of memory | Node condition `MemoryPressure`, Pods are `Evicted`, starting with those using more than they requested | Set realistic requests, move workloads |

Find an OOM kill:

```bash
kubectl get pods                               # RESTARTS column grows
kubectl describe pod api | grep -A6 'Last State'
kubectl get pod api -o jsonpath='{.status.containerStatuses[*].lastState.terminated.reason}'; echo
```

Change resources without opening an editor:

```bash
kubectl set resources deployment api -c api --limits=memory=256Mi --requests=memory=128Mi
```

`-c` picks one container; without it the change applies to every container in the Pod template. Changing the template of a Deployment starts a rollout. For a bare Pod, CPU and memory can be changed in place with `kubectl edit pod api --subresource resize` (in-place resize is stable since v1.35).

See what is reserved on a node, as opposed to used:

```bash
kubectl describe node w1 | grep -A8 'Allocated resources'
```

The percentages there are sums of requests and limits. They can exceed 100% for limits, and they say nothing about real usage. Compare them with `kubectl top node w1`.

## Exam traps

- Answering a "usage" question from `kubectl describe`. Usage comes only from `kubectl top`.
- Forgetting `-n` or `-l`. The heaviest Pod in the cluster is usually not the one the task asks about.
- Writing the whole output line to the answer file when the task asks for the name only.
- Sorting by the wrong resource. Read the task again: CPU or memory?
- Reading `137` as an application bug. 137 is 128 + 9, the process was killed with SIGKILL. Together with `OOMKilled` it means the memory limit.
- Raising the request when the container is OOMKilled. The request affects scheduling; the limit is what kills.
- Typing `--sort-by=.cpu` or a JSONPath. For `kubectl top` the value is the plain word `cpu` or `memory`.

## Find it in the docs

- [Resource metrics pipeline](https://kubernetes.io/docs/tasks/debug/debug-cluster/resource-metrics-pipeline/)
- [kubectl top](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_top/)
- [Resource management for Pods and containers](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)
- [Assign memory resources to containers and Pods](https://kubernetes.io/docs/tasks/configure-pod-container/assign-memory-resource/)
- [Resize CPU and memory resources assigned to containers](https://kubernetes.io/docs/tasks/configure-pod-container/resize-container-resources/)

## Try it

All of these only read:

```bash
kubectl top nodes
kubectl top pods -A --sort-by=memory | head
kubectl top pods -n kube-system --containers --sort-by=cpu | head
kubectl -n kube-system get deployment metrics-server
kubectl describe node w1 | grep -A8 'Allocated resources'
kubectl top pods -n kube-system --sort-by=cpu --no-headers | head -n1 | awk '{print $1}'
```

Then do the tasks for this topic.
