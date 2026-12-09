---
id: ts-logs
title: Manage and evaluate container output streams
domain: troubleshooting
competency: ts-logs
order: 4
minutes: 25
---

## The idea

A container's log is simply everything its main process writes to two streams: **stdout** (normal output) and **stderr** (errors). The container runtime captures both and the kubelet stores them as files on the node, under `/var/log/pods/`. `kubectl logs` asks the kubelet for those files. Both streams arrive mixed together, in time order.

Two consequences:

- An application that writes only to a file inside the container has an empty `kubectl logs`. You then read the file with `kubectl exec`.
- A container that never started has no log at all. For those, the evidence is in the Pod's **status** and **events**, which you read with `kubectl describe`.

So first ask: did the container start? Look at `kubectl get pods`, then pick the tool.

## kubectl logs, flag by flag

```bash
kubectl logs web-0                       # the default container of the Pod
kubectl logs web-0 -c sidecar            # a named container (needed in multi-container Pods)
kubectl logs web-0 --all-containers      # every container of the Pod
kubectl logs web-0 --previous            # the instance that ran before the last restart (-p)
kubectl logs web-0 -f                    # follow: keep printing new lines, Ctrl+C to stop
kubectl logs web-0 --tail=20             # only the last 20 lines
kubectl logs web-0 --since=10m           # only the last 10 minutes (5s, 2m, 3h)
kubectl logs web-0 --timestamps          # put the time in front of every line
kubectl logs -l app=web                  # all Pods with this label
kubectl logs -l app=web --all-containers --prefix   # --prefix shows which Pod and container wrote each line
kubectl logs deployment/web              # one Pod of the Deployment, chosen for you
```

Details that cost points:

- With `-l`, only the last **10** lines per Pod are printed unless you add `--tail=-1` (all lines) or another number.
- `--previous` is the key to restart loops. After a restart the new container may not have failed yet, so its log looks clean. The reason for the crash is in the log of the instance before it. The kubelet keeps exactly one previous instance.
- Init containers are containers too: `kubectl logs web-0 -c <init-container-name>`.
- Saving to a file is ordinary shell: `kubectl logs web-0 -c app | grep ERROR > /opt/errors.log`. `grep` is case-sensitive unless you add `-i`.

## Reading Pod states

| STATUS in `kubectl get pods` | Meaning | Where the reason is |
|---|---|---|
| `Pending` | Not scheduled to a node yet, or waiting for a volume | Events: `FailedScheduling` with `Insufficient cpu`, an untolerated taint, an unbound PersistentVolumeClaim |
| `ContainerCreating` for a long time | Node is preparing the Pod and something is missing | Events: `FailedMount` (missing ConfigMap, Secret or volume), network setup errors |
| `ErrImagePull`, `ImagePullBackOff` | The image cannot be downloaded: typo in name or tag, private registry without a pull secret | Events: `Failed to pull image "..."` |
| `CreateContainerConfigError` | The Pod refers to a ConfigMap or Secret, or a key in one, that does not exist | Events name the missing object or key |
| `Init:0/1`, `Init:Error`, `Init:CrashLoopBackOff` | An init container has not finished or is failing; the main containers wait for it | `kubectl logs <pod> -c <init-container>` |
| `CrashLoopBackOff`, `Error` | The container starts and then exits; the kubelet waits longer and longer between restarts | `kubectl logs --previous`, plus `Last State`, `Reason` and `Exit Code` in `describe` |
| `Running` but `0/1` under READY | The process runs but its readiness probe fails | Events: `Readiness probe failed` |

Common exit codes in `Last State`: `1` is an application error, `127` means a shell could not find the command it was told to run, `137` means killed, with reason `OOMKilled` when the memory limit was hit.

## describe and events

```bash
kubectl describe pod web-0               # status of each container, then Events at the bottom
kubectl get events --sort-by=.lastTimestamp               # namespace events, oldest first
kubectl get events -A --sort-by=.metadata.creationTimestamp
kubectl get events --field-selector type=Warning
kubectl events --for pod/web-0           # events of one object, already sorted by time
kubectl events --types=Warning
```

Events are separate objects that the cluster keeps for about one hour. Without `--sort-by`, `kubectl get events` is not in time order. In `describe`, read the container block first (`State`, `Last State`, `Reason`, `Exit Code`, `Restart Count`), then the events.

## Looking inside: exec and debug containers

```bash
kubectl exec web-0 -- env                        # run one command in the default container
kubectl exec web-0 -c app -- cat /var/log/app.log
kubectl exec -it web-0 -- sh                     # interactive shell
```

Everything after `--` is the command. `exec` needs a running container and a binary that exists in the image. Minimal images have no shell, and a crashing container is not running long enough. For those, use an **ephemeral container**: a temporary extra container added to the running Pod.

```bash
kubectl debug -it web-0 --image=busybox:1.36 --target=app
```

`--target=app` joins the process namespace of container `app`, so `ps` shows its processes. To inspect a Pod that crashes at once, make a copy with a different command:

```bash
kubectl debug web-0 -it --copy-to=web-debug --container=app -- sh
```

Delete the copy when you are done. For a node there is `kubectl debug node/w1 -it --image=busybox:1.36`, which mounts the node's filesystem at `/host`.

## Exam traps

- Running `kubectl logs` on a Pod in `ImagePullBackOff` or `Pending`. There is no container yet; use `describe`.
- Forgetting `-c` on a multi-container Pod and reading the wrong container.
- Forgetting `--previous` and concluding "the log shows no error".
- Trusting 10 lines from `-l` as the whole log.
- Fixing a bare Pod with `kubectl edit`: most fields cannot be changed. Save it with `kubectl get pod x -o yaml > x.yaml`, edit, then `kubectl replace --force -f x.yaml`. For a Deployment, edit the Deployment, never its Pods.

## Find it in the docs

- [kubectl logs](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_logs/)
- [Debug Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)
- [Debug running Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/)
- [Logging architecture](https://kubernetes.io/docs/concepts/cluster-administration/logging/)
- [Pod lifecycle](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/)

## Try it

A Pod that fails on purpose, in the `default` namespace, removed at the end:

```bash
kubectl run crash --image=busybox:1.36 -- sh -c 'echo starting; sleep 5; echo "fatal: no config" >&2; exit 1'
kubectl get pod crash -w                 # wait for a restart, then Ctrl+C
kubectl logs crash
kubectl logs crash --previous --timestamps
kubectl describe pod crash | grep -A8 'Last State'
kubectl events --for pod/crash
kubectl delete pod crash --now

kubectl -n kube-system logs -l k8s-app=kube-dns --tail=3 --prefix
kubectl get events -A --sort-by=.lastTimestamp | tail
```

Then do the tasks for this topic.
