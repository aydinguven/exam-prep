---
id: des-multi-03
title: Put an adapter next to an application
domain: design
competency: des-multi
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Pods with multiple containers
    url: https://kubernetes.io/docs/concepts/workloads/pods/#how-pods-manage-multiple-containers
  - label: Communicate between containers in the same Pod using a shared volume
    url: https://kubernetes.io/docs/tasks/access-application-cluster/communicate-containers-same-pod-shared-volume/
  - label: Volumes (emptyDir)
    url: https://kubernetes.io/docs/concepts/storage/volumes/#emptydir
---

## Task

An application writes its events to a file in its own format. The team's tooling expects `key=value` lines on standard output. Solve this without touching the application, with a second container that converts the format (the adapter pattern).

In namespace `des-multi-03`, create a Pod named `shop` with a volume named `feed` of type `emptyDir` and two regular containers:

1. Container `producer`, image `busybox:1.36`, mounts `feed` at `/var/log/shop` and runs:

   ```
   sh -c 'while true; do echo "$(date +%s) checkout 200" >> /var/log/shop/raw.log; sleep 2; done'
   ```

2. Container `adapter`, image `busybox:1.36`, mounts `feed` at `/input` and runs:

   ```
   sh -c 'tail -n +1 -F /input/raw.log | while read t s c; do echo "time=$t service=$s code=$c"; done'
   ```

When you finish, both containers must be running and `kubectl logs` for the container `adapter` must show lines such as `time=1796640000 service=checkout code=200`.

## Hints

### Hint

Let `kubectl run` write the first container for you, command included: `kubectl run shop --image=busybox:1.36 --dry-run=client -o yaml --command -- sh -c '<the producer command>' > shop.yaml`. Everything after `--command --` becomes the `command` list, already quoted correctly.

### Hint

In the file, rename the container to `producer`, copy the whole container entry and change the copy into `adapter`. Add `volumes:` with one `emptyDir` named `feed` and give each container a `volumeMounts` entry with its own `mountPath`.

### Hint

The two containers mount the same volume at different paths: `/var/log/shop/raw.log` in `producer` is `/input/raw.log` in `adapter`. If you write a command by hand, put the shell script on its own line as a list item after `- sh` and `- -c`, without extra quotes around it.

## Checks

- Pod shop has exactly the regular containers producer and adapter, both with image busybox:1.36
- Volume feed is an emptyDir mounted at /var/log/shop in producer and at /input in adapter
- Pod shop is Running and both containers are ready
- Container adapter sees the raw lines of producer in /input/raw.log
- kubectl logs for container adapter shows the lines in the new format

## Solution

```bash
k -n des-multi-03 run shop --image=busybox:1.36 --dry-run=client -o yaml --command -- \
  sh -c 'while true; do echo "$(date +%s) checkout 200" >> /var/log/shop/raw.log; sleep 2; done' > shop.yaml
vim shop.yaml
```

Edit the file until it looks like this:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: shop
  namespace: des-multi-03
spec:
  volumes:
  - name: feed
    emptyDir: {}
  containers:
  - name: producer
    image: busybox:1.36
    command:
    - sh
    - -c
    - while true; do echo "$(date +%s) checkout 200" >> /var/log/shop/raw.log; sleep 2; done
    volumeMounts:
    - name: feed
      mountPath: /var/log/shop
  - name: adapter
    image: busybox:1.36
    command:
    - sh
    - -c
    - tail -n +1 -F /input/raw.log | while read t s c; do echo "time=$t service=$s code=$c"; done
    volumeMounts:
    - name: feed
      mountPath: /input
```

```bash
k apply -f shop.yaml
k -n des-multi-03 get pod shop                       # READY 2/2
k -n des-multi-03 exec shop -c adapter -- tail -n 2 /input/raw.log
k -n des-multi-03 logs shop -c adapter --tail=3
```

Why it works: containers in one Pod have separate filesystems, so the only way for `adapter` to read the file of `producer` is a volume that both mount. The mount path is chosen per container, which is why the same file has two different paths. The adapter reads every raw line, prints it in the format the outside world expects, and its standard output is what `kubectl logs -c adapter` shows. The application itself was not changed, which is the point of the pattern. Both entries are under `containers`, so they start together and run side by side; `tail -F` keeps retrying in case the adapter is started before the file exists.
