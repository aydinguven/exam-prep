---
id: des-multi
title: Multi-container Pods, init containers and sidecars
domain: design
competency: des-multi
order: 3
minutes: 20
---

## The idea

A Pod is not one container. It is a small group of containers that always travel together, and they share three things:

- **Network**: one IP address for the whole Pod. The containers reach each other on `localhost`, so two of them cannot listen on the same port.
- **Volumes**: a volume is declared once for the Pod, and every container that mounts it sees the same files. Without a volume each container has its own filesystem.
- **Lifecycle**: they are scheduled to the same node, started as one Pod and deleted as one Pod.

Put a second container in a Pod only when it is a helper that needs the application's files or its `localhost`. A web server and its database are two Pods.

A Pod spec has three kinds of container:

| Kind | Where it is written | How it runs |
|---|---|---|
| Init container | `initContainers` | One at a time, in order. Each must exit with code 0 before the next starts. |
| Sidecar | `initContainers` with `restartPolicy: Always` | Starts in its place in that order, then keeps running next to the application. |
| Application container | `containers` | Started together once all init containers are done. |

## Build one: generate, then edit

There is no imperative command that adds a second container. Generate a Pod with one container and edit the file:

```bash
kubectl run web --image=nginx:1.27 --dry-run=client -o yaml > web.yaml
```

This is the edited result, with all three kinds:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web
spec:
  volumes:
  - name: html
    emptyDir: {}                     # lives as long as the Pod
  - name: logs
    emptyDir: {}
  initContainers:
  - name: prepare                    # 1. runs to completion first
    image: busybox:1.36
    command: ["sh", "-c", "echo made by prepare > /work/index.html"]
    volumeMounts:
    - name: html
      mountPath: /work
  - name: log-tail                   # 2. sidecar: started next, never waited for
    image: busybox:1.36
    restartPolicy: Always            # this line turns an init container into a sidecar
    command: ["tail", "-n", "+1", "-F", "/logs/access.log"]
    volumeMounts:
    - name: logs
      mountPath: /logs
      readOnly: true
  containers:
  - name: nginx                      # 3. the application, started last
    image: nginx:1.27
    volumeMounts:
    - name: html
      mountPath: /usr/share/nginx/html
    - name: logs
      mountPath: /var/log/nginx      # nginx writes access.log here
```

The same volume has a different path in each container: `mountPath` belongs to the container, the volume to the Pod.

## Init containers

Use an init container for work that must be finished before the application starts: wait for a Service to answer, fetch or generate a file. While they run, the Pod shows `Init:0/2` (finished/total) and is not ready. If one fails, the kubelet runs it again (unless the Pod's `restartPolicy` is `Never`), and the application containers are not started.

## Sidecars

A sidecar runs next to the application for the whole life of the Pod: a log shipper, a proxy. Since v1.33 the documented way to write one is an init container with `restartPolicy: Always`. That gives it guarantees a normal container does not have:

- It is started before the application containers.
- It is restarted on its own when it exits, whatever the Pod's `restartPolicy` is.
- On shutdown it is stopped after the application containers, so it can still ship their last log lines.
- In a Job it does not keep the Pod from completing.

The classic form is a second entry under `containers`. It still works and older material uses it, but there is no start order. If a task says "native sidecar" or mentions `restartPolicy`, use `initContainers`. If it says "add a second container", use `containers`.

**Adapter** is a sidecar that converts what the application produces into the format others expect. Example: the application writes its own log format to a file, and the adapter reads that file and prints standard `key=value` lines. The application is not changed.

**Ambassador** is a sidecar that handles the application's outgoing connections. The application talks to `localhost:6379`, and the ambassador in the same Pod forwards that to the right database for this environment.

Both are written like any other sidecar. The names describe the purpose, not a different YAML.

## Look inside

```bash
kubectl get pod web                        # READY 2/2: the sidecar counts as a container
kubectl describe pod web                   # section "Init Containers": State, Reason, Exit Code of each
kubectl logs web -c prepare                # -c picks the container; init containers have logs too
kubectl exec -it web -c log-tail -- sh
```

Without `-c`, `logs` and `exec` use the first application container and print which one they chose.

| STATUS in `kubectl get pod` | Meaning | Next step |
|---|---|---|
| `Init:0/2` | First init container is still running | `kubectl logs <pod> -c <init-name>` |
| `Init:Error`, `Init:CrashLoopBackOff` | An init container exits with an error, again and again | Same, plus `describe` for the exit code |

## Exam traps

- `restartPolicy: Always` for a sidecar goes on the init container itself, not on the Pod's `spec.restartPolicy`.
- An init container that never exits (and is not a sidecar) blocks the Pod forever. A sidecar that forgets `restartPolicy: Always` does exactly that.
- A sidecar starts before the application, so a file the application creates is not there yet. `tail -F` keeps retrying; `tail -f` exits with an error.
- A plain init container cannot have probes or `lifecycle` hooks. A sidecar can, and its `readinessProbe` counts towards the READY state of the Pod.
- A volume must be mounted in every container that needs it. A missing mount gives no error, only a missing file.
- The containers of an existing Pod cannot be added or removed. Recreate the Pod, or edit the Deployment's template and let it roll out.
- `kubectl run` names the container after the Pod. Rename it when the task gives container names.

## Find it in the docs

- [Pods: how Pods manage multiple containers](https://kubernetes.io/docs/concepts/workloads/pods/#how-pods-manage-multiple-containers)
- [Init containers](https://kubernetes.io/docs/concepts/workloads/pods/init-containers/)
- [Sidecar containers](https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/)
- [Communicate between containers in the same Pod using a shared volume](https://kubernetes.io/docs/tasks/access-application-cluster/communicate-containers-same-pod-shared-volume/)
- [Debug init containers](https://kubernetes.io/docs/tasks/debug/debug-application/debug-init-containers/)

## Try it

Save the Pod above as `web.yaml`, then:

```bash
kubectl create namespace try-multi
kubectl -n try-multi apply -f web.yaml
kubectl -n try-multi wait --for=condition=Ready pod/web --timeout=90s
kubectl -n try-multi get pod web                                   # 2/2 Running
kubectl -n try-multi describe pod web | grep -A8 'Init Containers'
kubectl -n try-multi exec web -c log-tail -- wget -qO- localhost   # nginx, reached on localhost
kubectl -n try-multi logs web -c log-tail                          # the access log line of that request
kubectl delete namespace try-multi
```

Then do the tasks for this topic.
