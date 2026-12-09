---
id: base-arch
title: How a cluster runs your application
domain: foundations
competency: base-arch
order: 1
minutes: 15
---

## The idea

You never start a container on a Kubernetes cluster yourself. You hand the cluster a description of what you want ("three copies of this image should be running") and the cluster makes it true, and keeps it true.

The description is an **object**: a Pod, a Deployment, a Service. What you asked for is the **desired state**. Programs called **controllers** compare the desired state with what really exists and act on the difference, over and over. That loop is called **reconciliation**. It is why a crashed container is restarted and why a deleted Pod of a Deployment comes back.

For the exam this gives you one working habit: change the desired state, then check that the cluster caught up. When it does not catch up, one step in the chain below is stuck, and the Pod's status and events tell you which.

## From kubectl apply to a running container

```text
you: kubectl apply -f web.yaml
        |
        v
   API server  ----  stores every object; everything else talks only to it
        |
        |  1. Deployment controller sees the new Deployment, creates a ReplicaSet
        |  2. ReplicaSet controller sees too few Pods, creates Pod objects
        |  3. scheduler sees Pods without a node, picks a node for each
        v
   kubelet on that node  ----  4. sees a Pod assigned to its node
        |
        v
   container runtime     ----  5. pulls the image, starts the containers
        |
        v
   kubelet reports status back to the API server: Running, Ready
```

| Piece | Its job, seen from your side |
|---|---|
| **API server** | The only door into the cluster. `kubectl` sends it your object; it checks who you are, checks the fields and stores the object. A rejected manifest is rejected here. |
| **Controllers** | One loop per kind of object. They create the objects one level down: Deployment, then ReplicaSet, then Pods. |
| **Scheduler** | Gives each new Pod a node, looking at free CPU and memory and at rules on the Pod and the nodes. Until then the Pod is `Pending`. |
| **kubelet** | The agent on every node. Starts the containers of the Pods assigned to its node, runs their probes, restarts them when they exit, reports their status. |
| **Container runtime** | Pulls images and runs containers, on the kubelet's orders. |

Nobody in this chain calls the next one. Each piece watches the API server for objects it has work for. That is why you can follow every step from outside with `kubectl`.

## Nodes, Pods and namespaces

A **node** is a machine in the cluster. The lab has three: `cp1` is the control plane, where the API server, the controllers and the scheduler run, and `w1` and `w2` are workers, where your Pods run. The control plane node is marked so that ordinary Pods are not placed on it.

A **Pod** is the smallest thing you can run: one or more containers that share one IP address and can share volumes. Most Pods have one container. A Pod is not repaired, it is replaced: the new one has a new name and a new IP address. Never rely on either.

A **namespace** is a folder for names. `web` in namespace `shop` and `web` in namespace `blog` are different objects. Almost every exam task names a namespace, and work done in the wrong one scores nothing.

```bash
kubectl get nodes
kubectl get pods -n kube-system -o wide     # the cluster's own Pods, and the node each runs on
kubectl get namespaces
```

## Desired state in practice

```bash
kubectl create deployment web --image=nginx:1.27 --replicas=2
kubectl get deployment,replicaset,pod -l app=web    # the chain the controllers built
kubectl delete pod -l app=web                       # both Pods are replaced within seconds
kubectl scale deployment web --replicas=0           # this is how you stop them
```

Deleting a Pod that a Deployment owns changes nothing in the long run, because the desired state still says 2. To stop or change an application, change the object that owns the Pods. A Pod you created directly (`kubectl run`) has no owner: delete it and it is gone.

Every object carries both sides. `spec` is what you asked for, `status` is what the cluster reports. `kubectl get deployment web -o yaml` shows `spec.replicas` and `status.readyReplicas` side by side.

## Reading where it stopped

| What you see | Stuck at | Look at |
|---|---|---|
| Deployment exists, no Pods at all | A controller could not create Pods | `kubectl describe replicaset <name>`, the events at the bottom |
| Pod `Pending`, NODE column `<none>` | Scheduler found no node that fits | `kubectl describe pod <name>`, event `FailedScheduling` |
| Pod `ContainerCreating` for a long time | kubelet waits for a volume, ConfigMap or Secret | `kubectl describe pod <name>`, events |
| `ErrImagePull`, `ImagePullBackOff` | Runtime cannot pull the image | The image name and tag in the Pod spec |
| `CrashLoopBackOff` | The container starts and exits, the kubelet keeps restarting it | `kubectl logs <name>`, `kubectl logs <name> --previous` |
| `Running` but READY `0/1` | The readiness probe fails | `kubectl describe pod <name>` |

The first two commands for anything that is not running:

```bash
kubectl describe pod <name>                                 # read the Events section at the bottom
kubectl get events --sort-by=.metadata.creationTimestamp    # everything in the namespace, oldest first
```

## Exam traps

- Deleting a failing Pod of a Deployment does not repair it. The replacement is built from the same template and fails the same way. Change the Deployment.
- `Pending` is not an application problem and `kubectl logs` shows nothing: no container has started. Read the events.
- A new Pod needs a few seconds. `ContainerCreating` right after you create something is normal; look again before you start debugging.
- `Running` means the container started, not that it works. The READY column tells you whether it is accepting traffic.
- You are not asked to repair the cluster itself in the CKAD. If a Pod does not start, the cause is in your objects.

## Find it in the docs

- [Kubernetes components](https://kubernetes.io/docs/concepts/overview/components/)
- [Controllers](https://kubernetes.io/docs/concepts/architecture/controller/)
- [Pods](https://kubernetes.io/docs/concepts/workloads/pods/)
- [Pod lifecycle](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/)
- [Debug Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)

## Try it

```bash
kubectl create namespace try-arch
kubectl -n try-arch create deployment web --image=nginx:1.27 --replicas=2
kubectl -n try-arch get events --sort-by=.metadata.creationTimestamp   # scheduled, pulled, created, started
kubectl -n try-arch get deployment,replicaset,pod -o wide

kubectl -n try-arch delete pod -l app=web
kubectl -n try-arch get pods                    # two new names

kubectl -n try-arch create deployment broken --image=nginx:9.99
kubectl -n try-arch get pods                    # ErrImagePull, then ImagePullBackOff
kubectl -n try-arch describe pod -l app=broken  # the reason is in the events
kubectl delete namespace try-arch
```

There are no tasks for this lesson. It is the map for everything that follows.
