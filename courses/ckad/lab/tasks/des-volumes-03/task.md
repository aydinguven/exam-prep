---
id: des-volumes-03
title: A Pod that waits for its volume forever
domain: design
competency: des-volumes
host: cp1
minutes: 7
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Persistent Volumes (claims as volumes)
    url: https://kubernetes.io/docs/concepts/storage/persistent-volumes/#claims-as-volumes
  - label: Storage Classes (volume binding mode)
    url: https://kubernetes.io/docs/concepts/storage/storage-classes/#volume-binding-mode
  - label: Debug Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/
---

## Task

In namespace `des-volumes-03`, the Pod `uploader` is meant to keep its files on the PersistentVolumeClaim `uploads-data`, mounted at `/srv/uploads`. The Pod has been `Pending` since it was created.

Find the cause and get the Pod running with that claim mounted.

- The claim `uploads-data` is correct as it is. Do not delete, recreate or change it, and do not create any other claim.
- You may delete and recreate the Pod `uploader`. Keep its name, its image `busybox:1.36`, its command and the mount path `/srv/uploads`.

## Hints

### Hint

A Pod that stays `Pending` has not been placed on a node. The scheduler says why in the events at the bottom of `kubectl -n des-volumes-03 describe pod uploader`.

### Hint

Compare the claim name in that event with `kubectl -n des-volumes-03 get pvc`. The claim itself is also `Pending`, but `kubectl describe pvc uploads-data` shows that it is only waiting for its first consumer. That is normal for this StorageClass and not the fault.

### Hint

The Pod refers to `upload-data`, the claim is called `uploads-data`. The volumes of an existing Pod cannot be edited, so save the Pod with `kubectl get pod uploader -o yaml > uploader.yaml`, correct `claimName` in the file, and recreate the Pod with `kubectl replace --force -f uploader.yaml`.

## Checks

- Pod uploader uses the claim uploads-data
- uploads-data is the only claim in the namespace and is Bound on StorageClass local-path with 1Gi
- Pod uploader is Running with image busybox:1.36 and the claim mounted at /srv/uploads
- The container wrote /srv/uploads/.ready on the volume

## Solution

```bash
k -n des-volumes-03 get pod,pvc                       # both Pending
k -n des-volumes-03 describe pod uploader | tail -n 4
#   persistentvolumeclaim "upload-data" not found
k -n des-volumes-03 describe pvc uploads-data | tail -n 3
#   WaitForFirstConsumer: waiting for first consumer to be created before binding

k -n des-volumes-03 get pod uploader -o yaml > uploader.yaml
sed -i 's/claimName: upload-data/claimName: uploads-data/' uploader.yaml
k replace --force -f uploader.yaml                    # deletes the Pod and creates it again

k -n des-volumes-03 get pod,pvc                       # after a few seconds: Running and Bound
k -n des-volumes-03 exec uploader -- ls -a /srv/uploads
```

Why it works: a Pod names its claim in `spec.volumes[].persistentVolumeClaim.claimName`, and the claim must exist under exactly that name in the Pod's own namespace. The scheduler could not find `upload-data`, so it never placed the Pod. The real claim looked broken too, but a claim on a StorageClass with `volumeBindingMode: WaitForFirstConsumer` stays `Pending` until a Pod that uses it is scheduled; nothing used it yet, because the only Pod asked for another name. Most of a Pod's spec, including its volumes, cannot be changed after creation, so the Pod has to be recreated: `kubectl replace --force` deletes it and creates it again from the file. Once the corrected Pod is scheduled, the volume is provisioned on its node, the claim becomes `Bound` and the container starts.
