---
id: obs-debug
title: Debugging applications
domain: observability
competency: obs-debug
order: 5
minutes: 27
---

## The idea

A debugging task gives you an application that does not work and asks you to make it work. The cause is always in the application's own objects (a Deployment, a Pod spec, a ConfigMap reference, a probe, a request), never in a node or the control plane.

Guessing wastes time. Use the same routine every time, cheapest look first, and stop as soon as you have the reason:

1. **`kubectl get`**: what state is it in? STATUS, READY, RESTARTS, NODE.
2. **`kubectl describe`**: what does the cluster say? The container's `State` and `Last State` (with `Reason` and `Exit Code`), then the Events at the bottom. For the whole namespace: `kubectl get events --sort-by=.lastTimestamp`.
3. **`kubectl logs`**: what does the application say? Add `--previous` after a restart.
4. **`kubectl exec`**: look inside a running container.
5. **`kubectl debug`**: bring tools into a Pod that has none, or work on a copy.

```bash
kubectl -n shop get pods -o wide
kubectl -n shop describe pod api-7c9f6d-x2k4p
kubectl -n shop logs api-7c9f6d-x2k4p --previous
```

Steps 3 to 5 need a started container. For a Pod that is `Pending` or cannot build its container, the answer is in `describe`.

Then fix the **owner**: a Pod of a Deployment is rebuilt from the Deployment's template, so editing or deleting the Pod repairs nothing.

## Read the status

| STATUS | What it means | Where the reason is | Usual causes |
|---|---|---|---|
| `Pending`, NODE empty | No node accepted the Pod | `FailedScheduling` event | Requests larger than any node's free CPU or memory; `nodeSelector` or affinity that no node matches; a taint the Pod does not tolerate; a PVC that is not bound (wrong `storageClassName` or claim name) |
| `ContainerCreating` for minutes | Node chosen, setup stuck | `FailedMount` event | A volume from a ConfigMap or Secret that does not exist |
| `ErrImagePull`, `ImagePullBackOff` | The image cannot be pulled | `Failed` event with the pull error | Wrong image name or tag, private registry without credentials |
| `CreateContainerConfigError` | The container cannot be built | `Failed` event naming the object or key | `env` or `envFrom` refers to a ConfigMap, Secret or key that does not exist |
| `CrashLoopBackOff` | Started, exited, restarted with growing delays | `logs --previous`, `Last State` | Wrong `command` or `args`, missing configuration, a liveness probe that kills it |
| `Running`, READY `0/1` | Readiness probe fails | `Unhealthy` event | Wrong probe port or path, application not listening |
| `Completed` | The main process ended with exit code 0 | `Last State` | Normal for a Job; in a Deployment the command finishes instead of running a server |
| `Error` | The main process ended with a non-zero code | `logs`, `Exit Code` | The application failed; its log says why |
| `OOMKilled` | Killed for using more memory than its limit | `Last State: Terminated`, `Reason: OOMKilled`, `Exit Code: 137` | Memory limit too low for the application |

Exit code 137 is 128 + 9: the process was killed with signal 9 (SIGKILL). With the reason `OOMKilled`, raise the memory **limit**, not the request: `kubectl set resources deployment api -c api --limits=memory=256Mi`.

## Look inside a running container

```bash
kubectl exec -it api-7c9f6d-x2k4p -c api -- sh       # a shell, if the image has one
kubectl exec deploy/api -- env                          # one command in one Pod of the Deployment
kubectl exec deploy/api -- wget -qO- http://127.0.0.1:8080/health
```

Files go in and out with `kubectl cp`, which needs `tar` in the image:

```bash
kubectl cp shop/api-7c9f6d-x2k4p:/var/log/app.log ./app.log -c api    # out of the Pod
kubectl cp ./fix.conf shop/api-7c9f6d-x2k4p:/tmp/fix.conf             # into the Pod
```

`exec` runs a program that already exists in the image. Minimal images have no shell, and `exec` then fails with an error that the executable was not found. That is the job of `kubectl debug`.

## Test from where a client stands

**A throwaway client Pod** checks the whole path a real client uses: DNS, Service, EndpointSlice and NetworkPolicy.

```bash
kubectl -n shop run probe --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 2 http://api:8080/health
```

`--rm` deletes the Pod when the command ends. From another namespace use `api.shop.svc.cluster.local`.

**Port forwarding** connects a port on `cp1` straight to a Pod, without the Service. It tells you whether the application itself answers:

```bash
kubectl -n shop port-forward pod/api-7c9f6d-x2k4p 8080:8080     # local:remote, runs until Ctrl+C
curl -s http://127.0.0.1:8080/health                           # in a second terminal
```

`port-forward svc/api 8080:8080` also works, but it only picks one Pod behind the Service.

## kubectl debug

**An ephemeral container** is a temporary extra container added to a Pod that is already running. The Pod is not restarted and keeps its name, UID and IP.

```bash
kubectl -n shop debug -it payments --image=busybox:1.36 --target=app
# inside: ps, wget -qO- http://127.0.0.1:8080, cat /proc/1/cmdline | tr '\0' ' '
```

- It brings its own image, so you get a shell and tools in a Pod whose image has neither.
- It shares the Pod's network: `127.0.0.1` reaches the application's ports.
- `--target=app` puts it in the process namespace of container `app`. `ps` then lists the application, as PID 1. Without `--target` you see only your own shell.
- `--profile` sets the security settings of the debug container: `general`, `baseline`, `restricted`, `netadmin` or `sysadmin`. In a namespace that enforces a Pod Security level, a debug container can be rejected unless you pass the matching one, for example `--profile=restricted`.
- It cannot be removed and is not restarted: after `exit` it stays in `spec.ephemeralContainers`, terminated, until the Pod is deleted. If your session only lost its connection, `kubectl attach -it payments -c <debugger-name>` gets you back in.

**A copy of the Pod** is the tool for a container that crashes too fast to look at. The copy is a new bare Pod; the original is not touched.

```bash
# same Pod, but container app starts a shell instead of its command
kubectl -n shop debug payments -it --copy-to=payments-dbg --container=app -- sh

# same Pod, container app with a different image
kubectl -n shop debug payments --copy-to=payments-dbg --set-image=app=busybox:1.36

# same Pod plus a busybox container that sees all its processes
kubectl -n shop debug payments -it --copy-to=payments-dbg --image=busybox:1.36 --share-processes

kubectl -n shop delete pod payments-dbg
```

`--share-processes` is already on by default with `--copy-to`. The copy has no owner and does not keep the original labels (unless you add `--keep-labels`), so no Service sends it traffic. Delete it when you are done.

## Exam traps

- Deleting a broken Pod as the "fix". Its Deployment creates the same broken Pod again. Change the template.
- Running `kubectl logs` against a container that never started. `Pending`, `ContainerCreating`, `CreateContainerConfigError` and image errors have no log: read the events.
- Forgetting `--target` with `kubectl debug`: `ps` shows only your own shell.
- Leaving a debug copy or a client Pod behind. An extra Pod can break a check that counts Pods.
- Misreading units when the event says `Insufficient cpu`. Read the requested value: `4` is four whole cores, `400m` is less than half of one.

## Find it in the docs

- [Debug Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)
- [Debug running Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/)
- [Ephemeral containers](https://kubernetes.io/docs/concepts/workloads/pods/ephemeral-containers/)
- [kubectl debug](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_debug/)
- [Debug Services](https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/)
- [Use port forwarding to access applications in a cluster](https://kubernetes.io/docs/tasks/access-application-cluster/port-forward-access-application-cluster/)
- [Pod lifecycle](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/)

## Try it

```bash
kubectl create namespace try-debug
kubectl -n try-debug create deployment web --image=nginx:1.27
kubectl -n try-debug expose deployment web --port=80
kubectl -n try-debug create deployment crash --image=busybox:1.36 -- sh -c 'echo "config /etc/app.conf missing" >&2; exit 1'
kubectl -n try-debug run stuck --image=nginx:1.27 --overrides='{"apiVersion":"v1","spec":{"nodeSelector":{"disk":"none-such"}}}'

kubectl -n try-debug get pods -o wide
kubectl -n try-debug describe pod stuck | tail -n 4             # FailedScheduling: node selector
kubectl -n try-debug logs deploy/crash --previous               # after the first restart

kubectl -n try-debug run client --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 2 http://web
POD=$(kubectl -n try-debug get pod -l app=web -o jsonpath='{.items[0].metadata.name}')
kubectl -n try-debug debug -it $POD --image=busybox:1.36 --target=nginx
# inside: ps, then wget -qO- http://127.0.0.1, then exit

kubectl delete namespace try-debug
```

Then do the tasks for this topic.
