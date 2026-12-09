---
id: des-multi-02
title: Ship a log file with a native sidecar
domain: design
competency: des-multi
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Sidecar containers
    url: https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/
  - label: Logging architecture (sidecar with a logging agent)
    url: https://kubernetes.io/docs/concepts/cluster-administration/logging/
  - label: Init containers
    url: https://kubernetes.io/docs/concepts/workloads/pods/init-containers/
---

## Task

In namespace `des-multi-02`, Deployment `ticker` runs one Pod. Its container `app` appends a line to the file `/var/log/app/app.log` every two seconds. The file lives in the `emptyDir` volume `logs`, and nothing prints it, so `kubectl logs` shows nothing for this application.

Add a sidecar container to the Deployment that prints the file to its own standard output:

- Name `log-tail`, image `busybox:1.36`.
- It runs the command `tail -n +1 -F /var/log/app/app.log`.
- It mounts the volume `logs` at `/var/log/app`.
- It must be a native sidecar: Kubernetes starts it before `app`, restarts it on its own if it exits, and stops it after `app`. A second entry under `containers` does not count.

Do not change the container `app`. When you finish, the new Pod must be ready and `kubectl logs` for the container `log-tail` must show the lines that `app` writes.

## Hints

### Hint

A native sidecar is written in the `initContainers` list of the Pod template, not in `containers`. One extra field on that init container tells Kubernetes to keep it running instead of waiting for it to finish.

### Hint

The field is `restartPolicy: Always`, set on the init container itself (not the Pod-level `restartPolicy`). `kubectl explain pod.spec.initContainers.restartPolicy` describes it.

### Hint

`kubectl -n des-multi-02 edit deployment ticker`, then add an `initContainers:` list next to `containers:` in `spec.template.spec` with `name`, `image`, `restartPolicy: Always`, `command` and a `volumeMounts` entry for `logs`. After saving, a new Pod shows `2/2` in the READY column.

## Checks

- Deployment ticker has log-tail as an init container with restartPolicy Always and image busybox:1.36
- log-tail mounts volume logs at /var/log/app, and app is still the only regular container
- The new Pod is rolled out and ready with the sidecar log-tail started
- kubectl logs for container log-tail shows the lines written by app

## Solution

Either run `k -n des-multi-02 edit deployment ticker` and add the `initContainers` block below to `spec.template.spec`, or patch it in from a file:

```bash
cat > sidecar.yaml <<'EOF'
spec:
  template:
    spec:
      initContainers:
      - name: log-tail
        image: busybox:1.36
        restartPolicy: Always
        command: ["tail", "-n", "+1", "-F", "/var/log/app/app.log"]
        volumeMounts:
        - name: logs
          mountPath: /var/log/app
EOF
k -n des-multi-02 patch deployment ticker --patch-file sidecar.yaml

k -n des-multi-02 rollout status deployment/ticker
k -n des-multi-02 get pods                               # READY 2/2
k -n des-multi-02 logs deploy/ticker -c log-tail --tail=5
```

Why it works: an init container with `restartPolicy: Always` is a sidecar. It is started in its place in the init sequence, but Kubernetes does not wait for it to exit: as soon as it has started, the Pod moves on to `app`, and the sidecar keeps running next to it for the whole life of the Pod. Both containers mount the same `emptyDir`, so `log-tail` can read the file `app` writes, and whatever a container prints to standard output is what `kubectl logs -c` shows. Because the sidecar starts first, the file does not exist yet at that moment: `tail -F` keeps retrying until it appears, where `tail -f` would exit with an error. On shutdown the order is reversed, so the sidecar still ships the last lines the application wrote.
