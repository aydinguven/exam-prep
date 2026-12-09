---
id: ma-12
title: A sidecar that streams a log file
domain: design
competency: des-multi
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Logging architecture, sidecar container with a logging agent
    url: https://kubernetes.io/docs/concepts/cluster-administration/logging/#sidecar-container-with-logging-agent
  - label: Communicate between containers in the same Pod using a shared volume
    url: https://kubernetes.io/docs/tasks/access-application-cluster/communicate-containers-same-pod-shared-volume/
---

## Task

Create a Pod named `receipts` in namespace `ma-12` with two regular containers (both listed under `spec.containers`) that share a volume:

- an `emptyDir` volume named `logs`, mounted in both containers at `/var/log/receipts`
- container `writer`: image `busybox:1.36`, command `sh -c "while true; do echo receipt printed >> /var/log/receipts/print.log; sleep 5; done"`
- container `tail`: image `busybox:1.36`, command `tail -n +1 -F /var/log/receipts/print.log`

`kubectl -n ma-12 logs receipts -c tail` must show the lines that `writer` appends to the file.

## Hints

### Hint

Generate a one-container Pod with `kubectl run receipts --image=busybox:1.36 --dry-run=client -o yaml`, save it to a file, then rename the container and copy its block for the second one.

### Hint

The volume is declared once under `spec.volumes` and mounted in each container with its own `volumeMounts` entry. Both entries use the same volume name and here also the same `mountPath`.

### Hint

Write each command as a YAML list: `command: ["sh", "-c", "while true; do ...; done"]` and `command: ["tail", "-n", "+1", "-F", "/var/log/receipts/print.log"]`. Check with `kubectl -n ma-12 logs receipts -c tail`.

## Checks

- Pod receipts is Running with the containers writer and tail, both busybox:1.36
- Volume logs is an emptyDir
- Both containers mount volume logs at /var/log/receipts
- Container writer appends to /var/log/receipts/print.log
- The log of container tail shows the lines written by writer

## Solution

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: receipts
  namespace: ma-12
spec:
  volumes:
  - name: logs
    emptyDir: {}
  containers:
  - name: writer
    image: busybox:1.36
    command: ["sh", "-c", "while true; do echo receipt printed >> /var/log/receipts/print.log; sleep 5; done"]
    volumeMounts:
    - name: logs
      mountPath: /var/log/receipts
  - name: tail
    image: busybox:1.36
    command: ["tail", "-n", "+1", "-F", "/var/log/receipts/print.log"]
    volumeMounts:
    - name: logs
      mountPath: /var/log/receipts
```

```bash
k apply -f receipts.yaml
k -n ma-12 get pod receipts                 # 2/2 Running
k -n ma-12 logs receipts -c tail            # receipt printed, one more line every 5 seconds
```

Why it works: the containers of a Pod have separate filesystems, but a volume of the Pod can be mounted into several of them, and then they see the same files. `writer` appends to a file in the shared `emptyDir`; `tail` reads that file and copies every line to its own standard output, which is what `kubectl logs` shows. This is the sidecar pattern for an application that logs to a file. `-F` makes `tail` wait for the file if it does not exist yet, so the start order of the two containers does not matter. An `emptyDir` lives as long as the Pod and is deleted with it.
