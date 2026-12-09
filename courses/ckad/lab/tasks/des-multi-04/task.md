---
id: des-multi-04
title: Pods that never get past Init
domain: design
competency: des-multi
host: cp1
minutes: 7
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Debug init containers
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-init-containers/
  - label: Init containers
    url: https://kubernetes.io/docs/concepts/workloads/pods/init-containers/
---

## Task

In namespace `des-multi-04`, Deployment `storefront` (2 replicas) has never become available: its Pods do not get as far as starting the container `web`. The backend it depends on, Deployment `inventory` with its Service, is healthy.

Find the cause and fix Deployment `storefront` so that both replicas become ready.

- The init container `wait-for-inventory` must stay, with its image, and must still wait for the backend to answer before `web` starts.
- Do not create or change any Service, and do not change Deployment `inventory`.

## Hints

### Hint

`kubectl -n des-multi-04 get pods` shows `Init:0/1` for the `storefront` Pods: none of the 1 init containers has finished. The main container is not the problem, it has not been started yet.

### Hint

An init container has logs like any other container: `kubectl -n des-multi-04 logs <pod> -c wait-for-inventory`. Compare the host name in the error with the output of `kubectl -n des-multi-04 get services`.

### Hint

The command waits for `http://inventry`, but the Service is called `inventory`. Correct the name with `kubectl -n des-multi-04 edit deployment storefront`. The Deployment then replaces the stuck Pods with new ones.

## Checks

- Init container wait-for-inventory still uses busybox:1.36 and its command now waits for the host inventory
- Both replicas of Deployment storefront are updated and ready
- The init container ran to completion in both storefront Pods

## Solution

```bash
k -n des-multi-04 get pods                                   # storefront-...   0/1   Init:0/1
k -n des-multi-04 describe pod -l app=storefront | grep -A12 'Init Containers'
k -n des-multi-04 logs deploy/storefront -c wait-for-inventory --tail=4
#   wget: bad address 'inventry'
#   waiting for the backend
k -n des-multi-04 get services                               # the Service is called inventory

k -n des-multi-04 edit deployment storefront                 # change http://inventry to http://inventory
k -n des-multi-04 rollout status deployment/storefront
k -n des-multi-04 get pods
```

Without an editor:

```bash
k -n des-multi-04 get deployment storefront -o yaml | sed 's#http://inventry#http://inventory#' | k replace -f -
```

Why it works: init containers run before the application containers, and each one must exit with code 0 before the Pod may continue. This one loops until an HTTP request to the backend succeeds. The host name in its command had a typo, so the name never resolved, the loop never ended and the Pods stayed in `Init:0/1`. The status column says which phase is stuck and the logs of the init container (`-c`) say why. Changing the command changes the Pod template, so the Deployment rolls out new Pods; in those the request succeeds, the init container exits and `web` starts. Removing the init container would also make the Pods start, but then `web` could come up before its backend is reachable, which is what the init container is there to prevent.
