---
id: obs-debug-04
title: Look inside a container that has no shell
domain: observability
competency: obs-debug
host: cp1
minutes: 8
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Debug running Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/
  - label: Ephemeral containers
    url: https://kubernetes.io/docs/concepts/workloads/pods/ephemeral-containers/
  - label: kubectl debug
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_debug/
---

## Task

In namespace `obs-debug-04` runs the Pod `ledger` with one container, `app`. Its image contains a single binary: no shell, no `ps`, no `cat`, so `kubectl exec` is of no use.

The process that runs as PID 1 in container `app` was started with an argument of the form `--session=<value>`. The value is different on every setup of this task.

1. Without deleting or recreating the Pod, attach an ephemeral debug container with the image `busybox:1.36` to it. The debug container must share the process namespace of container `app`.
2. From inside the debug container, read the command line of PID 1.
3. Write the value that follows `--session=` to the file `/opt/ckad/obs-debug-04/session.txt` on `cp1`. The file contains only that value, on one line.

## Hints

### Hint

`kubectl debug` adds a temporary container to a running Pod without restarting it. It needs the Pod name, `-it` for an interactive shell and `--image` for the tools you want to bring along.

### Hint

On its own the debug container only sees its own processes: `ps` would list just your shell. The option `--target=<container>` makes it join the process namespace of that container, and then PID 1 is the application.

### Hint

`kubectl -n obs-debug-04 debug -it ledger --image=busybox:1.36 --target=app` gives you a shell. `ps` prints the full command line of PID 1; `cat /proc/1/cmdline | tr '\0' ' '` does the same. Leave with `exit` and write the value to the file from `cp1`.

## Checks

- Pod ledger is still the Pod that setup created and has an ephemeral container with image busybox:1.36
- That ephemeral container targets container app
- File /opt/ckad/obs-debug-04/session.txt holds the session value from the command line of PID 1

## Solution

```bash
k -n obs-debug-04 exec -it ledger -- sh        # fails: there is no sh in the image

k -n obs-debug-04 debug -it ledger --image=busybox:1.36 --target=app
# inside the debug container:
ps                                             # PID 1: /pause --session=s-....
cat /proc/1/cmdline | tr '\0' ' '; echo
exit

# back on cp1, with the value you saw:
echo s-0123456789ab > /opt/ckad/obs-debug-04/session.txt

k -n obs-debug-04 get pod ledger -o jsonpath='{.spec.ephemeralContainers[*].name}'
```

Why it works: an ephemeral container is added to the existing Pod through a special subresource, so the Pod keeps its UID, its IP and its running containers. It brings its own image, here busybox with a shell and `ps`, and always shares the Pod's network. Process namespaces are separate per container unless you ask otherwise: `--target=app` puts the debug container in the process namespace of `app`, which is why PID 1 is the application and not your shell. Without `--target` you would read your own command line. `/proc/<pid>/cmdline` holds the arguments separated by zero bytes, hence the `tr`. In this lab the value reaches the Pod from a Secret through `$(SESSION_ID)` in `args`, so the Pod spec shows only the placeholder; the running process is where the resolved value can be seen. An ephemeral container cannot be removed again: it stays listed in the Pod until the Pod is deleted.
