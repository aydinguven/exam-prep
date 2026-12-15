---
id: obs-probes
title: Probes and health checks
domain: observability
competency: obs-probes
order: 2
minutes: 24
---

## The idea

Kubernetes knows by itself whether a container's process is running. It does not know whether the application inside works: a web server can be up and answer nothing, or still be loading its data. A **probe** is a small check that the kubelet (the agent on each node) runs against a container again and again. You describe the check, the kubelet acts on the result.

There are three probes. They use the same syntax and differ only in what happens on failure.

| Probe | Question | When it fails |
|---|---|---|
| `livenessProbe` | Is the application stuck? | The container is killed and started again. |
| `readinessProbe` | Can it take requests right now? | The Pod shows `0/1` and Services send it no traffic. No restart. |
| `startupProbe` | Has it finished starting? | The other two probes wait until it succeeds once. If it never does, the container is restarted. |

Without probes a container counts as alive and ready the moment its process starts.

## The four ways to check

| Mechanism | Success means |
|---|---|
| `httpGet` (`path`, `port`) | The HTTP status is 200 to 399 |
| `tcpSocket` (`port`) | The port accepts a connection |
| `exec` (`command`) | The command, run inside the container, exits with 0 |
| `grpc` (`port`) | The gRPC health service answers `SERVING` |

A probe has exactly one mechanism. `port` is the port the container listens on, never the port of a Service. For `httpGet` and `tcpSocket` it may also be the **name** of a container port (`port: http`). `grpc` needs the number.

`httpGet` has two optional fields: `scheme: HTTPS` when the application only speaks TLS (the default is `HTTP`), and `httpHeaders`, a list of `name` and `value` pairs to send with the request.

## Writing probes

No imperative command adds a probe. Generate the YAML, then type the probe in:

```bash
kubectl run api --image=nginx:1.27 --port=80 --dry-run=client -o yaml > api.yaml
kubectl create deployment api --image=nginx:1.27 --dry-run=client -o yaml > deploy.yaml
kubectl edit deployment api          # for an object that already exists
```

Probes belong to a **container**, at the same level as `image`:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: api
  labels:
    app: api
spec:
  containers:
  - name: api
    image: nginx:1.27
    ports:
    - containerPort: 80
    startupProbe:                # up to 12 x 5 = 60 seconds to start
      httpGet:
        path: /
        port: 80
      periodSeconds: 5
      failureThreshold: 12
    livenessProbe:               # restart after 3 failures, 10 seconds apart
      tcpSocket:
        port: 80
      periodSeconds: 10
      failureThreshold: 3
    readinessProbe:              # out of the Service after 2 failures
      exec:
        command: ["cat", "/usr/share/nginx/html/index.html"]
      initialDelaySeconds: 2
      periodSeconds: 5
      timeoutSeconds: 2
      failureThreshold: 2
```

An `exec` command is not run by a shell. For a pipe or `&&`, call one: `command: ["sh", "-c", "test -f /tmp/ready && test -s /tmp/data"]`.

## The timing fields

| Field | Default | Meaning |
|---|---|---|
| `initialDelaySeconds` | 0 | Wait after the container starts before the first probe |
| `periodSeconds` | 10 | Time between two probes |
| `timeoutSeconds` | 1 | A probe with no answer after this long counts as failed |
| `failureThreshold` | 3 | Failures in a row before the kubelet acts |
| `successThreshold` | 1 | Successes in a row to count as healthy again. Must be 1 for liveness and startup |

Two sums come up in tasks:

- A startup probe allows `initialDelaySeconds + failureThreshold x periodSeconds`. "The application may take 2 minutes to start, check every 10 seconds" is `periodSeconds: 10` and `failureThreshold: 12`.
- A liveness probe notices a hang after about `failureThreshold x periodSeconds`.

For a slow starter, add a startup probe and leave the liveness probe strict. A big `initialDelaySeconds` on the liveness probe is a guess that is wrong on a slow day.

## Lifecycle hooks and shutdown time

A probe runs again and again. A **lifecycle hook** runs once, at a fixed moment in the life of a container. Hooks go under `lifecycle` in the container, next to the probes.

| Hook | Runs | Typical use |
|---|---|---|
| `postStart` | Right after the container is created. It is not guaranteed to run before the container's own process. | Write a file, register with another system |
| `preStop` | Before the container is stopped because the Pod is deleted, replaced in a rollout or failed its liveness probe | Finish open requests, deregister |

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web
spec:
  terminationGracePeriodSeconds: 60      # Pod level, default 30
  containers:
  - name: web
    image: nginx:1.27
    lifecycle:
      postStart:
        exec:
          command: ["sh", "-c", "echo started > /usr/share/nginx/html/started.txt"]
      preStop:
        exec:
          command: ["sh", "-c", "nginx -s quit; sleep 5"]
```

A hook has one handler: `exec` (a command in the container), `httpGet` (`path` and `port`, as in a probe) or `sleep` (`seconds`).

This is what happens when a Pod is deleted:

1. The `preStop` hook runs to its end.
2. The container's main process gets the TERM signal.
3. When `terminationGracePeriodSeconds` have passed since the deletion, hook included, whatever still runs is killed.

"Give the application 60 seconds to shut down" is therefore `terminationGracePeriodSeconds: 60` under `spec` of the Pod, not under the container. If a hook fails, the container is killed. The event is `FailedPostStartHook` or `FailedPreStopHook`. A `preStop` hook does not run when the container ends by itself, as in a finished Job.

## How a failing probe shows up

```bash
kubectl get pods                                    # READY 0/1, or RESTARTS growing
kubectl describe pod api                            # the probes as configured, then Events
kubectl get events --field-selector reason=Unhealthy
kubectl get endpointslices -l kubernetes.io/service-name=api -o yaml | grep -B2 -A3 conditions
```

Every failed probe leaves a `Warning` event with the reason `Unhealthy`. Its message names the probe and what went wrong.

| Symptom | Cause | Fix |
|---|---|---|
| RESTARTS grows, `Liveness probe failed: ... connection refused` | The probe uses a port nobody listens on | Set the port the container listens on |
| RESTARTS grows, `HTTP probe failed with statuscode: 404` | Wrong `path` | Use a path the application serves |
| Restarted during every start, then `CrashLoopBackOff` | Liveness probe starts before the application is up | Add a startup probe |
| `Running` but `0/1`, `Readiness probe failed` | Wrong readiness probe, or the application really is not ready | Fix the probe or the application |
| Service answers from too few Pods | Pods are not ready: their entry in the EndpointSlice has `ready: false` | Same as above |
| Rollout never finishes | New Pods never become ready, so old ones are kept | Fix the probe in the Deployment |

## Exam traps

- Putting a probe under `spec` of the Pod. It goes under the container.
- Editing a probe on a running bare Pod is refused. Save it with `kubectl get pod api -o yaml > api.yaml`, edit, then `kubectl replace --force -f api.yaml`. On a Deployment, `kubectl edit` works and rolls out new Pods.
- "Fixing" a restart loop by deleting the liveness probe. If the task says the health check must stay, correct its port, path or timing.
- A failing readiness probe never restarts anything. If the container restarts, look at the liveness or startup probe.
- Expecting RESTARTS to go back to 0 after a fix. The count belongs to the Pod. A Deployment gives you new Pods; a bare Pod keeps its count.
- `failureThreshold: 1` on a liveness probe restarts the container on one slow answer.

## Find it in the docs

- [Configure liveness, readiness and startup probes](https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/)
- [Liveness, readiness and startup probes](https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/)
- [Pod lifecycle: container probes](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/#container-probes)
- [Attach handlers to container lifecycle events](https://kubernetes.io/docs/tasks/configure-pod-container/attach-handler-lifecycle-event/)

## Try it

```bash
kubectl create namespace try-probes
kubectl -n try-probes create deployment web --image=nginx:1.27 --replicas=2
kubectl -n try-probes expose deployment web --port=80

# a readiness probe that cannot succeed: nginx answers 404 on /nope
kubectl -n try-probes patch deployment web --type=json -p '[{"op":"add","path":"/spec/template/spec/containers/0/readinessProbe","value":{"httpGet":{"path":"/nope","port":80},"periodSeconds":3}}]'
kubectl -n try-probes get pods                      # the new Pod stays 0/1, the old ones keep serving
kubectl -n try-probes get events --field-selector reason=Unhealthy

# repair it and watch the rollout finish
kubectl -n try-probes patch deployment web --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/httpGet/path","value":"/"}]'
kubectl -n try-probes rollout status deployment/web
kubectl delete namespace try-probes
```

Then do the tasks for this topic.
