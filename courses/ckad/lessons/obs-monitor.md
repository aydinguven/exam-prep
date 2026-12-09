---
id: obs-monitor
title: Monitoring applications with kubectl
domain: observability
competency: obs-monitor
order: 3
minutes: 20
---

## The idea

The exam has no dashboards. Everything you need to know about a running application comes out of `kubectl`, from four places:

- **`kubectl get`** shows the current state in one line per object.
- **`kubectl describe`** shows one object in detail, with its recent events.
- **Events** are short messages the cluster writes when something happens to an object: scheduled, image pulled, probe failed, volume not found.
- **`kubectl top`** shows how much CPU and memory Pods and nodes use right now.

Most monitoring tasks ask you to find one fact (which Pod, which node, which reason) and write it to a file. The skill is knowing which of the four holds it.

## Resource usage: kubectl top

```bash
kubectl top pods                          # Pods of the current namespace
kubectl top pods -n shop --sort-by=cpu    # highest CPU first; the other value is memory
kubectl top pods -A --sort-by=memory      # all namespaces
kubectl top pods -l app=web               # only Pods with this label
kubectl top pod web-0 --containers        # one line per container
kubectl top pods --no-headers             # no title line, handy for head and awk
kubectl top nodes                         # usage per node, also as a percentage
```

The numbers come from **metrics-server**, an add-on that collects usage from the kubelet of every node and offers it through the Metrics API. Three things follow:

- No metrics-server, no `kubectl top`. The error is `Metrics API not available`.
- The values are a recent sample, not live. A Pod created less than a minute ago may be missing or show `error: metrics not available yet`. Wait and repeat.
- CPU is in millicores: `250m` is a quarter of one core. Memory is in mebibytes (`Mi`).

`kubectl top` shows what is **used**. What a Pod asked for (requests and limits) is in its spec and in `kubectl describe`.

To write the heaviest Pod to a file:

```bash
kubectl top pods -n shop --sort-by=cpu --no-headers | head -n1 | awk '{print $1}' > /opt/answer.txt
```

## State at a glance: get and describe

```bash
kubectl get pods -o wide                  # adds IP and NODE
kubectl get pods -w                       # watch: prints a line on every change, Ctrl+C stops
kubectl get pods --show-labels
kubectl get pods --sort-by=.metadata.creationTimestamp
kubectl get deploy,rs,pods                # several kinds at once
kubectl describe pod web-0
```

Read `kubectl get pods` column by column: READY is ready containers out of all containers, STATUS is the phase or the reason a container waits (`CrashLoopBackOff`, `ImagePullBackOff`, `ContainerCreating`), RESTARTS counts container restarts.

In `kubectl describe pod`, read the container block first (`State`, `Last State` with `Reason` and `Exit Code`, `Restart Count`), then `Conditions`, then `QoS Class`, then the `Events` at the bottom.

## Events

```bash
kubectl events                                         # current namespace, oldest first
kubectl events --for pod/web-0                         # events of one object
kubectl events --types=Warning                         # only warnings
kubectl events --for pod/web-0 --types=Warning

kubectl get events --sort-by=.lastTimestamp            # the older command: unsorted without --sort-by
kubectl get events --field-selector type=Warning
kubectl get events --field-selector involvedObject.name=web-0,type=Warning
kubectl get events -A --sort-by=.metadata.creationTimestamp
```

Every event has a TYPE (`Normal` or `Warning`), a REASON (one word such as `Scheduled`, `Pulled`, `BackOff`, `Unhealthy`, `FailedMount`, `FailedScheduling`), the OBJECT it belongs to and a MESSAGE. The newest line is the last one. Events are kept for about an hour, then they are gone.

Events live in the namespace of their object. With the wrong `-n` you get `No resources found`.

## Single facts with jsonpath

Everything `get` and `describe` print comes from the object's fields. `-o jsonpath` prints one field and nothing else, which is exactly what an answer file needs. Find the path with `kubectl get pod web-0 -o yaml`.

| Fact | Path |
|---|---|
| Node the Pod runs on | `{.spec.nodeName}` |
| Phase (`Pending`, `Running`, `Succeeded`, `Failed`) | `{.status.phase}` |
| QoS class | `{.status.qosClass}` |
| Pod IP | `{.status.podIP}` |
| Restart count of the first container | `{.status.containerStatuses[0].restartCount}` |
| Restart count of container `app` | `{.status.containerStatuses[?(@.name=="app")].restartCount}` |
| Why the last instance ended | `{.status.containerStatuses[0].lastState.terminated.reason}` |
| Is the Pod ready | `{.status.conditions[?(@.type=="Ready")].status}` |

```bash
kubectl get pod web-0 -o jsonpath='{.status.qosClass}' > /opt/qos.txt
kubectl get pods -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.containerStatuses[0].restartCount}{"\n"}{end}'
kubectl get pods --sort-by='.status.containerStatuses[0].restartCount'      # most restarts last
kubectl get pods -o custom-columns=NAME:.metadata.name,NODE:.spec.nodeName,QOS:.status.qosClass
```

The **QoS class** is computed from the resources of all containers of a Pod. `Guaranteed`: every container has CPU and memory limits equal to its requests. `BestEffort`: no container has any request or limit. `Burstable`: everything in between.

## Exam traps

- Sorting `kubectl top` by eye. Use `--sort-by=cpu` or `--sort-by=memory`; the first line is the highest.
- Writing the title line or the whole line into an answer file that must contain "only the name". Use `--no-headers` and `awk '{print $1}'`, or type the name with `echo`.
- Answering "most CPU" from the limits in the spec. Limits are a ceiling, `kubectl top` is the use.
- `kubectl get events` without `--sort-by` is not in time order. "Most recent" then means nothing.
- Forgetting the quotes around a jsonpath with a filter: the shell needs `'...'` around `[?(@.name=="app")]`.
- QoS class names are spelled `Guaranteed`, `Burstable`, `BestEffort`. Copy them from the status, do not type them from memory.

## Find it in the docs

- [kubectl quick reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)
- [kubectl top](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_top/)
- [kubectl events](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_events/)
- [JSONPath support](https://kubernetes.io/docs/reference/kubectl/jsonpath/)
- [Resource metrics pipeline](https://kubernetes.io/docs/tasks/debug/debug-cluster/resource-metrics-pipeline/)
- [Pod quality of service classes](https://kubernetes.io/docs/concepts/workloads/pods/pod-qos/)

## Try it

```bash
kubectl create namespace try-monitor
kubectl -n try-monitor create deployment busy --image=busybox:1.36 -- sh -c 'while true; do :; done'
kubectl -n try-monitor set resources deployment busy --limits=cpu=100m     # keep the loop small
kubectl -n try-monitor run idle --image=nginx:1.27
kubectl -n try-monitor run broken --image=nginx:9.99.99       # this tag does not exist

kubectl -n try-monitor get pods -o wide
kubectl -n try-monitor events --for pod/broken --types=Warning
kubectl -n try-monitor get pod idle -o jsonpath='{.spec.nodeName}{"\n"}'
kubectl -n try-monitor get pods -o custom-columns='NAME:.metadata.name,QOS:.status.qosClass,RESTARTS:.status.containerStatuses[0].restartCount'

kubectl -n try-monitor top pods --sort-by=cpu       # empty or an error at first: repeat after a minute
kubectl delete namespace try-monitor
```

Then do the tasks for this topic.
