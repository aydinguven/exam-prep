---
id: xb-17
title: A Deployment with two faults
domain: troubleshooting
competency: ts-logs
host: cp1
minutes: 7
difficulty: 3
kind: troubleshoot
snapshot: false
docs:
  - label: Debug Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/
  - label: Configure liveness, readiness and startup probes
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/
  - label: Images
    url: https://kubernetes.io/docs/concepts/containers/images/
---

## Task

Deployment `api` in namespace `xb-17` was rolled out with mistakes: none of its Pods is ready and Service `api` has no endpoints.

The application is a plain `nginx:1.27` web server that listens on port `80` and answers on path `/`.

Fix the Deployment so that both replicas are ready and `http://api` answers from inside the namespace.

- Keep the readiness probe as an HTTP check. Do not remove it.
- Do not change the Service.

## Hints

### Hint

`kubectl -n xb-17 get pods` shows the first problem in the STATUS column. `kubectl -n xb-17 describe pod <pod>` prints the exact image the node tried to pull in the events. Read the image name letter by letter.

### Hint

After the image is fixed the Pods are `Running` but stay `0/1`. Running and ready are different things: a Pod only becomes an endpoint of a Service when its readiness probe succeeds. `describe pod` shows "Readiness probe failed" with the address and port that were tried.

### Hint

Compare the probe's port with the port the container listens on. `kubectl -n xb-17 set image deployment/api api=nginx:1.27` fixes the image; the probe is easiest to fix with `kubectl -n xb-17 edit deployment api`.

## Checks

- Deployment api uses the image nginx:1.27
- The readiness probe is still an HTTP GET on path / and now targets port 80
- Deployment api has 2 ready, up-to-date replicas
- Service api answers on port 80 from inside the cluster

## Solution

```bash
k -n xb-17 get pods                              # ImagePullBackOff
k -n xb-17 describe pod -l app=api | grep -i -A3 'failed'
# Failed to pull image "ngnix:1.27" ...          # typo in the image name

k -n xb-17 set image deployment/api api=nginx:1.27
k -n xb-17 get pods                              # Running, but 0/1
k -n xb-17 describe pod -l app=api | grep -i readiness
# Readiness probe failed: Get "http://192.168.x.x:8080/": connect: connection refused

k -n xb-17 patch deployment api --type=json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/httpGet/port","value":80}]'
k -n xb-17 rollout status deployment/api
k -n xb-17 get endpointslices                    # two endpoints
k -n xb-17 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://api
```

Why it works: two independent faults hid behind each other. The image name `ngnix` does not exist in the registry, so the kubelet could not pull it and the container never started (`ImagePullBackOff`). Once the image is right the container runs, but the readiness probe asked port 8080 while nginx listens on 80. A failing readiness probe does not restart anything; it only keeps the Pod out of the Service's endpoints, so the Service still had nowhere to send traffic and the rollout never completed. With the probe on port 80 the Pods report ready, the EndpointSlice fills and the Service answers. Always re-check after the first fix: the first error you find is not always the only one.
