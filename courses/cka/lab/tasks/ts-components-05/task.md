---
id: ts-components-05
title: A new Service that nobody can reach
domain: troubleshooting
competency: ts-components
host: cp1
minutes: 10
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Debug Services
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/
  - label: kube-proxy reference
    url: https://kubernetes.io/docs/reference/command-line-tools-reference/kube-proxy/
---

## Task

In namespace `ts-components-05` the Deployment `web` (2 Pods, `nginx:1.27`) is exposed by the Service `web` on port 80. The Pods are running and answer on their own IP addresses, and the Service has endpoints, but a request to the Service's cluster IP times out from every node:

```bash
curl -m 3 http://$(kubectl -n ts-components-05 get svc web -o jsonpath='{.spec.clusterIP}')
```

Services created earlier still work. The Service and the Deployment are correct and must not be changed.

Find the broken cluster add-on and repair it so that the cluster IP answers.

## Hints

### Hint

A cluster IP is not a real address on any machine. A component on every node turns it into rules that forward the traffic to the Pods. If the Pods and the EndpointSlice are fine (`kubectl -n ts-components-05 get endpointslices`), look at that component: `kubectl -n kube-system get pods -o wide | grep kube-proxy`.

### Hint

The kube-proxy Pods are in `CrashLoopBackOff`. They are ordinary Pods of a DaemonSet, so `kubectl -n kube-system logs <pod>` works. The error names a file that kube-proxy cannot open.

### Hint

`kubectl -n kube-system get ds kube-proxy -o yaml`: compare the `--config` flag in `command` with the `mountPath` of the `kube-proxy` volume and the key in `kubectl -n kube-system describe cm kube-proxy`. Correct the flag with `kubectl -n kube-system edit ds kube-proxy`.

## Checks

- All kube-proxy Pods are up to date and ready
- Service web answers on its cluster IP from cp1

## Solution

```bash
k -n ts-components-05 get pods,svc,endpointslices -o wide     # all fine
k -n kube-system get pods -o wide | grep kube-proxy           # CrashLoopBackOff on every node
k -n kube-system logs ds/kube-proxy | tail -n 5
# ... open /var/lib/kube-proxy/kube-proxy.conf: no such file or directory

k -n kube-system describe cm kube-proxy | head -n 20          # the key is config.conf
k -n kube-system get ds kube-proxy -o yaml | grep -n -e '--config' -e mountPath

k -n kube-system edit ds kube-proxy
#   - --config=/var/lib/kube-proxy/kube-proxy.conf   ->   - --config=/var/lib/kube-proxy/config.conf

k -n kube-system rollout status ds/kube-proxy
curl -m 3 http://$(k -n ts-components-05 get svc web -o jsonpath='{.spec.clusterIP}')
```

Why it works: kube-proxy runs on every node as a DaemonSet in `kube-system`. It watches Services and EndpointSlices and writes the packet-forwarding rules that make a cluster IP lead to a Pod. Its configuration comes from the ConfigMap `kube-proxy`, mounted at `/var/lib/kube-proxy`, and the DaemonSet's `--config` flag pointed at a file name that is not in that mount, so every kube-proxy Pod exited at start. Rules that were already on the nodes stay there, which is why old Services kept working and only the new one was dead. Unlike the control plane components, kube-proxy and CoreDNS are normal workloads managed through the API, so you repair them with `kubectl edit`, not by editing files on a node.
