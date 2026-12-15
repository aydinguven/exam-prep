---
id: ts-network
title: Troubleshoot services and networking
domain: troubleshooting
competency: ts-network
order: 5
minutes: 25
---

## The idea

When a client calls `http://shop`, a chain of independent pieces has to work:

1. **DNS**: CoreDNS turns the name `shop` into the Service's ClusterIP.
2. **Service to Pods**: the Service's label selector picks Pods. The IPs of the picked Pods that are Ready are stored in **EndpointSlices**.
3. **kube-proxy** on every node turns ClusterIP plus EndpointSlices into forwarding rules.
4. **Ports**: traffic goes to the Service's `targetPort` on the Pod, where the application must be listening.
5. **NetworkPolicy** may drop the packets on the way.

"The Service does not work" means one link is broken. Test the links in a fixed order; the first one that fails is your answer.

## A test client you can always get

Most application images have no network tools. Start a throwaway Pod in the client's namespace that deletes itself on exit:

```bash
kubectl -n shop run tmp --rm -it --restart=Never --image=busybox:1.36 -- sh
```

Inside it:

```sh
wget -qO- -T 3 http://shop:8080          # by Service name; -T 3: give up after 3 s
wget -qO- -T 3 http://10.96.44.7:8080    # by ClusterIP: skips DNS
wget -qO- -T 3 http://10.244.1.25:80    # by Pod IP: skips the Service as well
nslookup shop.shop.svc.cluster.local     # ask DNS directly
cat /etc/resolv.conf                     # which DNS server and search domains the Pod uses
```

How it fails tells you where to look:

| What the client says | Meaning | Look at |
|---|---|---|
| `bad address 'shop'` | The name did not resolve | DNS, or a wrong name or namespace |
| `connection refused`, at once | Reached a machine, but nothing listens on that port; or the Service has no endpoints | `targetPort`, selector |
| Hangs, then `download timed out` | Packets are dropped | NetworkPolicy, or kube-proxy or the Pod network |

## The chain, link by link

```bash
# 1. Are the Pods Running and Ready (1/1)? Note IPs and labels.
kubectl -n shop get pods -o wide --show-labels

# 2. Does the Service have endpoints?
kubectl -n shop get service shop -o wide          # the SELECTOR column
kubectl -n shop get endpointslices -l kubernetes.io/service-name=shop
kubectl -n shop describe service shop             # Selector, Port, TargetPort, Endpoints

# 3. Do the ports line up?
kubectl -n shop get pod <pod> -o jsonpath='{.spec.containers[*].ports}'; echo

# 4. Is there a NetworkPolicy?
kubectl -n shop get networkpolicy
kubectl -n shop describe networkpolicy <name>

# 5. Are the cluster-wide pieces healthy?
kubectl -n kube-system get pods -l k8s-app=kube-dns -o wide
kubectl -n kube-system get pods -l k8s-app=kube-proxy -o wide
```

| Finding | Cause | Fix |
|---|---|---|
| EndpointSlice has no addresses (`<unset>`) | Selector matches no Pod, or the matching Pods are not Ready | Make the selector equal to the Pod labels: `kubectl set selector service shop app=shop`, or `kubectl edit service shop`. If Pods are not Ready, fix their readiness probe |
| Endpoints exist, Pod IP answers on port 80, Service refuses | `targetPort` is not the port the container listens on | Set `targetPort` to the real port |
| Service answers on its ClusterIP, not by name | DNS | See the DNS section |
| Request hangs; a policy selects the target Pods | The `from` selector or the port in the policy does not match the client | Correct the policy or add one that allows the client |
| Fails on one node only | kube-proxy or the network plugin Pod on that node is down | `kubectl -n kube-system logs <kube-proxy-pod>` |

The Service fields that matter:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: shop
  namespace: shop
spec:
  selector:
    app: shop            # must equal the labels of the Pods, key and value
  ports:
  - port: 8080           # where clients connect on the Service
    targetPort: 80       # where the container listens (a number or a port name)
    protocol: TCP
```

`kubectl get endpoints` still works but the Endpoints API is deprecated. EndpointSlices are the source of truth.

## DNS

Names a Pod can use for Service `shop` in namespace `shop`:

| Form | Works from |
|---|---|
| `shop` | Pods in the same namespace only |
| `shop.shop` (`<service>.<namespace>`) | any namespace |
| `shop.shop.svc.cluster.local` | any namespace; the full name (FQDN) |

Short names work because the Pod's `/etc/resolv.conf` has search domains (`<namespace>.svc.cluster.local svc.cluster.local cluster.local`) and a `nameserver` line holding the ClusterIP of Service `kube-dns`.

If no name resolves anywhere, check CoreDNS itself:

```bash
kubectl -n kube-system get deployment coredns              # READY 2/2?
kubectl -n kube-system get pods -l k8s-app=kube-dns
kubectl -n kube-system logs -l k8s-app=kube-dns --tail=20
kubectl -n kube-system get endpointslices -l kubernetes.io/service-name=kube-dns
kubectl -n kube-system get configmap coredns -o yaml       # the Corefile
```

If CoreDNS is healthy and only the Pods on one node resolve nothing, look at `kubectl exec <pod> -- cat /etc/resolv.conf`. The kubelet writes the `nameserver` line from `clusterDNS` in `/var/lib/kubelet/config.yaml` on that node. It must be the ClusterIP of Service `kube-dns` (`kubectl -n kube-system get svc kube-dns`). Correct it, `sudo systemctl restart kubelet`, and recreate the Pods.

Usual causes: the Deployment is scaled to 0, or the Pods crash because of a mistake in the Corefile (the log names the line). After editing the ConfigMap run `kubectl -n kube-system rollout restart deployment coredns`.

## NetworkPolicy

A Pod that no policy selects accepts everything. Once a policy selects it for ingress, only what a rule allows gets in and the rest is dropped without any message. `spec.podSelector` says which Pods a policy protects; `ingress.from` and `ports` say who gets in. Policies only add up, so the fix is to correct the rule or add an allowing policy. With egress policies, check that DNS (UDP and TCP port 53) is allowed out.

## Exam traps

- Testing from `cp1` with `curl <service-name>`. Nodes do not use cluster DNS. Test from a Pod.
- Stopping at "endpoints exist". They prove the selector, not the port.
- Editing Pod labels to match the Service when the Pods belong to a Deployment. Fix the Service selector instead.
- Deleting a NetworkPolicy to make traffic flow when the task says it must stay.

## Find it in the docs

- [Debug Services](https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/)
- [Debugging DNS resolution](https://kubernetes.io/docs/tasks/administer-cluster/dns-debugging-resolution/)
- [DNS for Services and Pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)
- [EndpointSlices](https://kubernetes.io/docs/concepts/services-networking/endpoint-slices/)
- [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)

## Try it

Build a working Service in the `default` namespace, walk the chain, then clean up:

```bash
kubectl create deployment hello --image=nginx:1.27 --replicas=2
kubectl expose deployment hello --port=8080 --target-port=80
kubectl get pods -l app=hello -o wide --show-labels
kubectl get service hello -o wide
kubectl get endpointslices -l kubernetes.io/service-name=hello
kubectl run tmp --rm -it --restart=Never --image=busybox:1.36 -- sh -c 'cat /etc/resolv.conf; nslookup hello.default.svc.cluster.local; wget -qO- -T 3 http://hello:8080 | head -n 4'
kubectl -n kube-system get pods -l k8s-app=kube-dns
kubectl delete service hello
kubectl delete deployment hello
```

Then do the tasks for this topic.
